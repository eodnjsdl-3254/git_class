/*
===============================================================================
SQL & 데이터베이스 통합 개인과제

Part 5. 윈도우 함수를 활용한 영업부서 및 제품별 판매 실적 분석
===============================================================================

[과제 개요 및 실무 시나리오]
개별 거래를 유지하면서 부서 평균과 전체 판매금액 및 거래 비중을 분석합니다.

[과제 목표]
윈도우 함수, CASE WHEN 및 비즈니스 지표 해석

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
- View: base_sales (Part 4에서 생성)
- 테이블: sales, products, product_groups, customers, sales_departments

[제출 결과물]
- part5_window_function_department_sales_analysis.sql
- 문제별 SQL 코드, 실행 결과 또는 화면 캡처
- 검증 결과 및 판단 근거, 필수 설명(주석)
- 기존 Part 1~4와 동일한 GitHub 저장소에 제출

[실행 전 확인]
Part 4를 먼저 완료하고 base_sales View가 존재하는지 확인하세요.
===============================================================================
*/

-- 현재 DB("PHRMCY_CMPN")의 관계형 테이블 및 base_sales View가 생성된 public 스키마 사용
SET search_path TO public;


/* ============================================================================
문제 5-1. 윈도우 함수를 활용한 영업부서 및 제품별 판매 실적 분석
===============================================================================
[필수 요구사항]
1. Part 4에서 생성한 base_sales View를 사용하세요.
2. AVG(), SUM() 윈도우 함수로 다음 값을 계산하세요.
   dept_avg_sales: 부서 평균 거래 판매금액
   dept_total_sales: 부서 전체 판매금액
   sales_diff = sale_amount - dept_avg_sales
   sales_ratio = (sale_amount / dept_total_sales) * 100
3. CASE WHEN으로 sales_level을 생성하세요.
   평균 초과: 개별 금액 > 부서 평균
   평균 동일: 개별 금액 = 부서 평균
   평균 미만: 개별 금액 < 부서 평균
4. 다음 10개 컬럼을 출력하세요.
   sale_id, sale_date, sales_dept_name, product_name, sale_amount,
   dept_avg_sales, dept_total_sales, sales_diff, sales_ratio, sales_level
5. 평균, 차이, 비중은 소수점 둘째 자리까지 표시하세요.
   평균 초과 여부는 반올림 전 값으로 판단하세요.
6. sales_dept_id 오름차순, sale_amount 내림차순, sale_id 오름차순으로 정렬하세요.
7. 결과 행 수가 base_sales 행 수와 동일한지 확인하세요.

[유의사항]
정수 나눗셈 및 분모가 0인 경우를 고려하세요.
===============================================================================
*/

-- 5-1. 개별 거래의 영업부서 평균 대비 판매 실적 분석 SQL 작성
WITH dept_metrics AS (
    SELECT
        sale_id,
        sale_date,
        sales_dept_id,
        sales_dept_name,
        product_name,
        sale_amount,
        AVG(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_avg_raw,
        SUM(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_total_raw
    FROM base_sales
)
SELECT
    sale_id,
    sale_date,
    sales_dept_name,
    product_name,
    sale_amount,
    ROUND(dept_avg_raw, 2) AS dept_avg_sales,
    dept_total_raw AS dept_total_sales,
    ROUND(sale_amount - dept_avg_raw, 2) AS sales_diff,
    ROUND((sale_amount::NUMERIC / NULLIF(dept_total_raw, 0)) * 100, 2) AS sales_ratio,
    CASE
        WHEN sale_amount > dept_avg_raw THEN '평균 초과'
        WHEN sale_amount = dept_avg_raw THEN '평균 동일'
        ELSE '평균 미만'
    END AS sales_level
FROM dept_metrics
ORDER BY
    sales_dept_id ASC,
    sale_amount DESC,
    sale_id ASC;


-- 분석 결과와 base_sales의 행 수 비교 SQL 작성
WITH analysis_result AS (
    SELECT
        sale_id,
        AVG(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_avg_raw,
        SUM(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_total_raw
    FROM base_sales
)
SELECT
    (SELECT COUNT(*) FROM base_sales) AS base_sales_row_count,
    (SELECT COUNT(*) FROM analysis_result) AS analysis_row_count,
    (SELECT COUNT(*) FROM base_sales) - (SELECT COUNT(*) FROM analysis_result) AS row_count_diff;


-- 해석에 필요한 추가 확인 SQL 작성 (부서별 평균·전체금액·건수·최대 단일거래 비중·미수현황 요약)
WITH dept_metrics AS (
    SELECT
        sale_id,
        sales_dept_id,
        sales_dept_name,
        product_name,
        sale_amount,
        payment_status,
        AVG(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_avg_raw,
        SUM(sale_amount) OVER (PARTITION BY sales_dept_id) AS dept_total_raw
    FROM base_sales
)
SELECT
    sales_dept_id,
    sales_dept_name,
    COUNT(*) AS transaction_count,
    COUNT(*) FILTER (WHERE sale_amount > dept_avg_raw) AS above_avg_count,
    COUNT(*) FILTER (WHERE sale_amount < dept_avg_raw) AS below_avg_count,
    ROUND(MAX(dept_avg_raw), 2) AS dept_avg_sales,
    MAX(dept_total_raw) AS dept_total_sales,
    ROUND(MAX((sale_amount::NUMERIC / NULLIF(dept_total_raw, 0)) * 100), 2) AS max_single_tx_ratio,
    COUNT(*) FILTER (WHERE payment_status <> '결제완료') AS unpaid_or_partial_count,
    COALESCE(SUM(sale_amount) FILTER (WHERE payment_status <> '결제완료'), 0) AS unpaid_or_partial_amount
FROM dept_metrics
GROUP BY
    sales_dept_id,
    sales_dept_name
ORDER BY
    dept_avg_sales DESC;


/* ============================================================================
[필수 설명 및 결과 해석]
1. 평균 거래 판매금액이 가장 높은 부서와 낮은 부서 및 각각의 평균을 제시하세요.
답변:
- 평균 거래 판매금액이 가장 높은 부서: 충청영업팀(D05), 평균 1,560,650.13원 (거래 15건, 부서 전체 판매금액 23,409,752원)
- 평균 거래 판매금액이 가장 낮은 부서: 강원영업팀(D06), 평균 618,447.81원 (거래 16건, 부서 전체 판매금액 9,895,165원)
충청영업팀의 건당 평균 판매금액은 강원영업팀 대비 약 2.52배 높은 수준입니다.

2. 한 부서를 선택하여 판매 비중이 가장 높은 거래의 비중과 의미를 설명하세요.
답변:
충청영업팀(D05)에서 판매 비중이 가장 높은 거래는 S20250315(2025-06-20, 인펙트주, 4,074,000원)이며,
부서 전체 판매금액(23,409,752원)의 17.40%를 단일 거래 1건이 차지하고 있습니다.
충청영업팀은 전체 15건 중 평균 초과 거래가 4건에 불과하고 11건이 평균 미만이며, 상위 3건의 비중 합계만 44.12%에 달해
소수 대형 거래에 매출이 집중된 구조임을 보여줍니다. 따라서 대형 거래처·핵심 품목의 유지 여부에 따라 부서 실적 변동성이 커질 수 있습니다.

3. 평균 거래 판매금액 1위 부서가 전체 판매금액도 1위인지 거래 건수와 관련지어 설명하세요.
답변:
아니요. 평균 거래 판매금액 1위인 충청영업팀(D05, 평균 1,560,650.13원)은 거래 건수가 15건에 그쳐
부서 전체 판매금액은 23,409,752원으로 7개 부서 중 5위에 머물렀습니다.
반면 전체 판매금액 1위는 호남영업팀(D04, 34,490,967원)으로, 평균 거래 판매금액은 1,326,575.65원(2위)이지만
거래 건수가 26건으로 가장 많아 총매출 1위를 달성했습니다. (2위 영남영업팀 역시 25건, 평균 1,283,179.64원, 총액 32,079,491원)
즉, 총판매금액은 건당 평균 금액과 거래 건수의 곱으로 결정되므로 건당 단가가 높아도 거래 빈도가 낮으면 전체 실적 선두가 되기 어렵습니다.

4. 평균 및 전체 판매금액만으로 업무 성과를 평가할 때의 한계를 설명하세요.
답변:
- 소수 고액 거래에 의한 평균 왜곡: 충청영업팀(15건 중 4건만 평균 초과)이나 수도권병원2팀(단일 거래 최대 비중 19.98%)처럼 소수 대형 거래가 부서 평균과 총액을 끌어올려 전반적인 영업 활동력을 과대평가할 수 있습니다.
- 수금 안정성(결제 상태) 미반영: 판매금액만 보면 미결제·부분결제 리스크를 파악할 수 없습니다. 실제로 충청영업팀은 전체 23,409,752원 중 4,585,480원(3건), 강원영업팀은 9,895,165원 중 4,508,941원(6건)이 미결제 또는 부분결제 상태입니다.
- 수익성(마진·할인율) 및 반품률 누락: 프로모션·병원입찰 등에 따른 할인 부담, 제품별 원가·이익률, 그리고 반품 발생 규모가 반영되지 않아 실질 이익 기여도를 판단하기 어렵습니다.
- 시장 환경 및 투입 자원 차이 미고려: 부서별 담당 권역의 시장 규모, 영업 인원 수, 거래처 수 등 기초 여건 차이를 반영하지 못하므로 목표 달성률·거래처당 매출·수금률·이익률 등의 지표를 함께 평가해야 합니다.

===============================================================================
*/

/*
[제출 전 확인]
[x] AVG와 SUM을 윈도우 함수로 사용했다.
[x] PARTITION BY 기준은 영업부서 ID이다.
[x] 개별 거래 행을 유지하고 결과 행 수를 검증했다.
[x] 판매 비중의 분모는 부서 전체 판매금액이다.
[x] 차이, 분류, 반올림 및 정렬 조건을 충족했다.
[x] 실제 수치로 지표와 성과 평가의 한계를 설명했다.
[x] 실행 결과 또는 화면 캡처와 SQL 파일을 GitHub에 제출했다.
*/
