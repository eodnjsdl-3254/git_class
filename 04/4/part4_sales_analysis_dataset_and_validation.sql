/*
===============================================================================
SQL & 데이터베이스 통합 개인과제

Part 4. 판매 실적 분석을 위한 데이터셋 구성 및 검증
===============================================================================

[과제 개요 및 실무 시나리오]
판매 거래와 제품·제품군·거래처·영업부서 정보를 결합하고 분석용 View를 구성합니다.

[과제 목표]
복수 테이블 JOIN, View 생성 및 데이터 정합성 검증

[사용 환경]
- PostgreSQL, DBeaver

[데이터베이스 준비 안내]
Part 0 SQL을 실행하여 관계형 테이블을 준비하세요.
분석 기간: 2025-04-01 이상, 2025-07-01 미만
반품을 제외한 모든 판매 거래를 분석합니다. 결제 상태는 제한하지 않습니다.
할인 등이 반영된 sale_amount를 사용하며 기존 테이블을 수정하거나 삭제하지 않습니다.

[사용 데이터]
- 원본 파일: 제약회사_제품판매_데이터.csv
- 스키마: public (초기 DB 설정 01_init_db.sql 기준)
- 테이블: sales, products, product_groups, customers, sales_departments

[제출 결과물]
- part4_sales_analysis_dataset_and_validation.sql
- 문제별 SQL 코드, 실행 결과 또는 화면 캡처
- 검증 결과 및 판단 근거, 필수 설명(주석)
- 기존 Part 1~3과 동일한 GitHub 저장소에 제출

[실행 전 확인]
===============================================================================
*/

-- 현재 DB("PHRMCY_CMPN")의 관계형 테이블이 생성된 public 스키마 사용
SET search_path TO public;


/* ============================================================================
문제 4-1. 판매 실적 분석을 위한 데이터셋 구성 및 검증
===============================================================================
[필수 요구사항]
1. sales를 기준으로 products, product_groups, customers, sales_departments를 결합하세요. PK와 FK를 확인하여 JOIN 조건을 작성하세요.
2. 공통 기간 및 반품 제외 조건을 적용하세요.
3. 다음 14개 컬럼을 출력하세요.
   sale_id, sale_date, product_id, product_name, product_group_name,
   sales_dept_id, sales_dept_name, customer_name, customer_type,
   customer_region, sales_type, quantity, sale_amount, payment_status
4. 조회 쿼리를 base_sales라는 View로 생성하세요.
5. View 조회 결과를 sale_date 오름차순, sale_id 오름차순으로 정렬하세요.
6. 아래 검증 항목을 SQL로 확인하세요.

[참고 SQL]
INNER JOIN, LEFT JOIN, WHERE, CREATE VIEW, COUNT(*), COUNT(DISTINCT ...), IS NULL, SUM()
===============================================================================
*/

-- 4-1. View 생성 SQL 작성
CREATE OR REPLACE VIEW base_sales AS
SELECT
    s.sale_id,
    s.sale_date,
    s.product_id,
    p.product_name,
    pg.product_group_name,
    s.sales_dept_id,
    d.sales_dept_name,
    c.customer_name,
    c.customer_type,
    c.customer_region,
    s.sales_type,
    s.quantity,
    s.sale_amount,
    s.payment_status
FROM sales AS s
INNER JOIN products AS p
    ON s.product_id = p.product_id
INNER JOIN product_groups AS pg
    ON p.product_group_id = pg.product_group_id
INNER JOIN customers AS c
    ON s.customer_id = c.customer_id
INNER JOIN sales_departments AS d
    ON s.sales_dept_id = d.sales_dept_id
WHERE s.sale_date >= DATE '2025-04-01'
  AND s.sale_date < DATE '2025-07-01'
  AND s.sales_type <> '반품';


-- View 조회 및 정렬 SQL 작성
SELECT
    sale_id,
    sale_date,
    product_id,
    product_name,
    product_group_name,
    sales_dept_id,
    sales_dept_name,
    customer_name,
    customer_type,
    customer_region,
    sales_type,
    quantity,
    sale_amount,
    payment_status
FROM base_sales
ORDER BY
    sale_date ASC,
    sale_id ASC;


-- 검증 1. 결합 전 거래 건수 (동일 기간 및 반품 제외 조건)
SELECT
    COUNT(*) AS before_join_count
FROM sales
WHERE sale_date >= DATE '2025-04-01'
  AND sale_date < DATE '2025-07-01'
  AND sales_type <> '반품';


-- 검증 2. 결합 후 거래 건수
SELECT
    COUNT(*) AS after_join_count
FROM base_sales;


-- 검증 3. 전체 행 수와 고유 sale_id 개수 비교
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT sale_id) AS distinct_sale_id_count,
    COUNT(*) - COUNT(DISTINCT sale_id) AS duplicate_count
FROM base_sales;


-- 검증 4. 제품명, 제품군명, 거래처명, 영업부서명, 판매금액의 NULL 건수
SELECT
    COUNT(*) FILTER (WHERE product_name IS NULL) AS product_name_null_count,
    COUNT(*) FILTER (WHERE product_group_name IS NULL) AS product_group_name_null_count,
    COUNT(*) FILTER (WHERE customer_name IS NULL) AS customer_name_null_count,
    COUNT(*) FILTER (WHERE sales_dept_name IS NULL) AS sales_dept_name_null_count,
    COUNT(*) FILTER (WHERE sale_amount IS NULL) AS sale_amount_null_count
FROM base_sales;


-- 검증 5. 동일 조건의 결합 전후 판매금액 합계 비교
SELECT
    (
        SELECT SUM(sale_amount)
        FROM sales
        WHERE sale_date >= DATE '2025-04-01'
          AND sale_date < DATE '2025-07-01'
          AND sales_type <> '반품'
    ) AS before_join_total_amount,
    (
        SELECT SUM(sale_amount)
        FROM base_sales
    ) AS after_join_total_amount,
    (
        SELECT SUM(sale_amount)
        FROM sales
        WHERE sale_date >= DATE '2025-04-01'
          AND sale_date < DATE '2025-07-01'
          AND sales_type <> '반품'
    ) - (
        SELECT SUM(sale_amount)
        FROM base_sales
    ) AS amount_diff;


/* ============================================================================
[필수 설명 및 결과 해석]
1. 각 JOIN 키를 선택한 이유를 PK/FK 관계 중심으로 설명하세요.
답변:
- sales.product_id = products.product_id: sales 테이블의 외래키(FK)인 product_id로 products 테이블의 기본키(PK)를 참조하여 거래별 제품 정보를 결합했습니다.
- products.product_group_id = product_groups.product_group_id: sales에는 제품군 ID가 직접 없으므로 products 테이블의 외래키(FK)인 product_group_id를 통해 product_groups의 기본키(PK)와 계층적으로 연결했습니다.
- sales.customer_id = customers.customer_id: sales의 외래키(FK)로 customers의 기본키(PK)를 연결해 거래처명·유형·지역 정보를 결합했습니다.
- sales.sales_dept_id = sales_departments.sales_dept_id: sales의 외래키(FK)로 sales_departments의 기본키(PK)를 연결해 영업부서 정보를 결합했습니다.
모든 결합이 자식 테이블의 FK와 부모 마스터 테이블의 PK 간 다대일(N:1) 관계로 이루어지므로 1건의 거래가 여러 행으로 증폭되지 않습니다.

2. INNER JOIN 또는 LEFT JOIN 선택 이유와 분석 목적에 대한 적합성을 설명하세요.
답변:
본 데이터베이스 스키마(Part 0)에서 sales의 product_id, sales_dept_id, customer_id와 products의 product_group_id는 모두 NOT NULL 및 FOREIGN KEY 제약조건으로 참조 무결성이 강제되어 있습니다.
따라서 모든 판매 거래는 반드시 유효한 제품·제품군·거래처·영업부서 마스터에 매핑되므로, 결측 속성 없는 완전한 분석용 데이터셋(base_sales)을 구성하기 위해 INNER JOIN을 선택했습니다.
실제 검증에서도 결합 전후 거래 건수가 모두 140건으로 동일하고 주요 속성 NULL이 0건으로 확인되어, 거래 누락 없이 분석 목적에 적합하게 결합되었습니다.

3. 반품 제외 이유와 반품 포함 시 판매금액의 의미를 설명하세요.
답변:
반품 거래는 수량(quantity)과 판매금액(sale_amount)이 음수로 기록되어 있어, 2분기 실제 판매 실적 규모·부서별 평균 거래금액·제품별 판매 비중 및 순위 분석(Part 5~6)에 포함하면 평균과 비중 지표가 왜곡될 수 있기 때문에 제외했습니다.
반품을 제외한 합계(164,379,915원)는 2분기 총판매금액(Gross Sales)을 의미하며, 만약 2분기 반품 3건(-1,161,700원)을 포함하면 판매금액 합계(163,218,215원)는 총판매금액에서 반품 취소액을 차감한 순판매금액(Net Sales)을 의미하게 됩니다.

4. 실제 검증 수치를 근거로 거래 누락 및 중복 여부를 판단하세요.
답변:
- 거래 누락 여부: 결합 전 sales 테이블의 동일 조건(2025년 2분기, 반품 제외) 거래 건수는 140건이며, 5개 테이블 결합 후 base_sales View의 거래 건수도 140건으로 일치하므로 거래 누락이 없습니다.
- 거래 중복 여부: base_sales의 전체 행 수(140건)와 고유 sale_id 개수(140건)가 동일(차이 0건)하므로 JOIN 과정에서 행 중복이 발생하지 않았습니다.
- 속성 결측 및 금액 정합성: product_name, product_group_name, customer_name, sales_dept_name, sale_amount의 NULL 건수가 모두 0건이며, 결합 전후 판매금액 합계 역시 164,379,915원(차이 0원)으로 완전히 일치하여 데이터 정합성이 검증되었습니다.

===============================================================================
*/

/*
[제출 전 확인]
[x] 5개 테이블을 정확한 키로 결합했다.
[x] 제품과 제품군의 연결 관계를 확인했다.
[x] 기간 및 반품 제외 조건과 14개 컬럼을 충족했다.
[x] base_sales를 생성하고 지정된 순서로 조회했다.
[x] 거래 단위, 중복, NULL, 판매금액 합계를 검증했다.
[x] 실제 수치와 JOIN 및 필터링 선택 근거를 설명했다.
[ ] 실행 결과 또는 화면 캡처와 SQL 파일을 GitHub에 제출했다.
*/
