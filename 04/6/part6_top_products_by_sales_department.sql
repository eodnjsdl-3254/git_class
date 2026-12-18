/*
===============================================================================
SQL & 데이터베이스 통합 개인과제

Part 6. 윈도우 함수를 활용한 영업부서별 판매 상위 제품 분석
===============================================================================

[과제 개요 및 실무 시나리오]
부서별 제품 판매 실적과 순위, 판매 비중을 분석하여 주요 관리 제품을 파악합니다.

[과제 목표]
GROUP BY, DENSE_RANK, 윈도우 SUM 및 CTE 또는 서브쿼리 활용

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
- part6_top_products_by_sales_department.sql
- 문제별 SQL 코드, 실행 결과 또는 화면 캡처
- 검증 결과 및 판단 근거, 필수 설명(주석)
- 기존 Part 1~5와 동일한 GitHub 저장소에 제출

[실행 전 확인]
Part 4를 먼저 완료하고 base_sales View가 존재하는지 확인하세요.
===============================================================================
*/

-- 현재 DB("PHRMCY_CMPN")의 관계형 테이블 및 base_sales View가 생성된 public 스키마 사용
SET search_path TO public;


/* ============================================================================
문제 6-1. 윈도우 함수를 활용한 영업부서별 판매 상위 제품 분석
===============================================================================
[필수 요구사항]
1. base_sales View를 사용하세요.
2. GROUP BY로 영업부서별·제품별 판매금액 합계(product_sales)를 계산하세요.
3. DENSE_RANK()로 부서별 독립 순위(product_rank)를 계산하세요.
   판매금액 내림차순으로 순위를 부여하고 동점은 동일 순위로 처리하세요.
4. SUM() 윈도우 함수로 제품별 판매 비중을 계산하세요.
   product_sales_ratio = (부서별 제품 판매금액 / 부서 전체 판매금액) * 100
5. CTE 또는 서브쿼리로 순위 3위 이내 제품만 조회하세요. 공동 순위는 모두 포함하세요.
6. 다음 7개 컬럼을 출력하세요.
   sales_dept_id, sales_dept_name, product_id, product_name,
   product_sales, product_rank, product_sales_ratio
7. 판매 비중은 소수점 둘째 자리까지 표시하세요.
8. sales_dept_id, product_rank, product_id 순으로 모두 오름차순 정렬하세요.

[참고 SQL]
GROUP BY, SUM(), DENSE_RANK() OVER (...), PARTITION BY, WITH ... AS (...)
===============================================================================
*/

-- 6-1. 영업부서별 판매 상위 제품 분석 SQL 작성
WITH dept_product_sales AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        SUM(sale_amount) AS product_sales
    FROM base_sales
    GROUP BY
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name
),
ranked_products AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        product_sales,
        DENSE_RANK() OVER (
            PARTITION BY sales_dept_id
            ORDER BY product_sales DESC
        ) AS product_rank,
        SUM(product_sales) OVER (
            PARTITION BY sales_dept_id
        ) AS dept_total_sales
    FROM dept_product_sales
)
SELECT
    sales_dept_id,
    sales_dept_name,
    product_id,
    product_name,
    product_sales,
    product_rank,
    ROUND((product_sales::NUMERIC / NULLIF(dept_total_sales, 0)) * 100, 2) AS product_sales_ratio
FROM ranked_products
WHERE product_rank <= 3
ORDER BY
    sales_dept_id ASC,
    product_rank ASC,
    product_id ASC;


-- 해석에 필요한 추가 확인 SQL 1: 부서별 취급 제품 수, 1위 비중 및 상위 3개 제품 집중도 요약
WITH dept_product_sales AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        SUM(sale_amount) AS product_sales
    FROM base_sales
    GROUP BY
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name
),
ranked_products AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        product_sales,
        DENSE_RANK() OVER (
            PARTITION BY sales_dept_id
            ORDER BY product_sales DESC
        ) AS product_rank,
        SUM(product_sales) OVER (
            PARTITION BY sales_dept_id
        ) AS dept_total_sales
    FROM dept_product_sales
)
SELECT
    sales_dept_id,
    sales_dept_name,
    COUNT(*) AS sold_product_count,
    MAX(dept_total_sales) AS dept_total_sales,
    MAX(product_sales) FILTER (WHERE product_rank = 1) AS top1_product_sales,
    ROUND(
        (MAX(product_sales) FILTER (WHERE product_rank = 1))::NUMERIC
        / NULLIF(MAX(dept_total_sales), 0) * 100,
        2
    ) AS top1_ratio,
    ROUND(
        (SUM(product_sales) FILTER (WHERE product_rank <= 3))::NUMERIC
        / NULLIF(MAX(dept_total_sales), 0) * 100,
        2
    ) AS top3_cumulative_ratio
FROM ranked_products
GROUP BY
    sales_dept_id,
    sales_dept_name
ORDER BY
    top1_ratio DESC;


-- 해석에 필요한 추가 확인 SQL 2: 여러 부서 Top 3에 공통 진입한 제품 현황
WITH dept_product_sales AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        SUM(sale_amount) AS product_sales
    FROM base_sales
    GROUP BY
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name
),
ranked_products AS (
    SELECT
        sales_dept_id,
        sales_dept_name,
        product_id,
        product_name,
        product_sales,
        DENSE_RANK() OVER (
            PARTITION BY sales_dept_id
            ORDER BY product_sales DESC
        ) AS product_rank
    FROM dept_product_sales
)
SELECT
    product_id,
    product_name,
    COUNT(*) AS top3_dept_count,
    STRING_AGG(
        sales_dept_id || ' ' || sales_dept_name || '(' || product_rank || '위)',
        ', '
        ORDER BY sales_dept_id
    ) AS top3_departments
FROM ranked_products
WHERE product_rank <= 3
GROUP BY
    product_id,
    product_name
HAVING
    COUNT(*) >= 2
ORDER BY
    top3_dept_count DESC,
    product_id ASC;


/* ============================================================================
[필수 설명 및 결과 해석]
1. 각 영업부서에서 판매금액이 가장 높은 제품을 제시하세요.
답변:
- D01 수도권병원1팀 : P020 인펙트주        (3,455,625원, 비중 13.81%)
- D02 수도권병원2팀 : P010 프로바이오캡슐  (2,995,655원, 비중 24.28%)
- D03 영남영업팀    : P027 글루코밸런스정  (6,620,504원, 비중 20.64%)
- D04 호남영업팀    : P020 인펙트주        (4,092,915원, 비중 11.87%)
- D05 충청영업팀    : P020 인펙트주        (4,074,000원, 비중 17.40%)
- D06 강원영업팀    : P004 리피다운정 20mg (1,887,600원, 비중 19.08%)
- D07 온라인사업팀  : P004 리피다운정 20mg (7,622,472원, 비중 28.08%)

2. 여러 부서에서 높은 순위를 나타내는 동일 제품과 판매 특성을 설명하세요.
답변:
- P004 리피다운정 20mg (순환기계·정제): 4개 부서(강원영업팀 1위, 온라인사업팀 1위, 영남영업팀 2위, 호남영업팀 3위)에서 Top 3에 진입했습니다.
  2분기 전체 9건, 656개 판매(총 17,145,700원)로 기준 단가(28,600원)와 높은 거래 빈도·판매 수량이 결합되어 정상판매·프로모션·병원입찰 전 유형에서 고르게 매출을 창출하는 전사 핵심 주력 제품입니다.
- P020 인펙트주 (감염질환·주사제): 3개 부서(수도권병원1팀, 호남영업팀, 충청영업팀)에서 모두 1위를 차지했습니다.
  2분기 전체 거래는 4건(328개)으로 빈도는 낮지만 기준 단가가 48,500원으로 전 제품 중 가장 높아 소수 거래만으로도 부서 1위에 오르는 고단가 임팩트형 제품입니다.
- P011 브레스온흡입액 (호흡기계·흡입액): 2개 부서(수도권병원2팀 2위, 강원영업팀 2위)에서 상위권을 기록했으며, 기준 단가(35,400원)가 높아 적은 거래 건수(4건, 192개) 대비 매출 기여도가 큽니다.

3. 1위 제품 판매 비중이 가장 높은 부서를 확인하고 판매 집중도 관점에서 설명하세요.
답변:
1위 제품 판매 비중이 가장 높은 부서는 온라인사업팀(D07)으로, 1위 제품인 리피다운정 20mg(7,622,472원)이 부서 전체 판매금액(27,143,482원)의 28.08%를 차지합니다.
상위 3개 제품(리피다운정 20mg, 뉴로패치, 리피다운정 10mg)의 비중 합계도 55.90%로 7개 부서 중 가장 높아(2위 수도권병원2팀: 1위 24.28%, 상위 3개 52.63%), 특정 주력 품목에 대한 매출 의존도가 매우 높은 구조입니다.
반면 호남영업팀(1위 11.87%, 상위 3개 32.65%, 17개 제품 판매)과 수도권병원1팀(1위 13.81%, 상위 3개 34.78%, 17개 제품 판매)은 여러 제품에 매출이 고르게 분산되어 있습니다.
매출 집중도가 높은 부서는 주력 제품의 품절·경쟁 심화·약가 인하 시 실적 변동 리스크가 크므로, 핵심 품목의 재고·공급 관리 강화와 함께 중하위 품목 육성을 통한 포트폴리오 분산 전략이 필요합니다.

4. 판매금액이 높은 제품을 수익성이 높다고 판단할 수 있는지와 필요한 추가 데이터를 설명하세요.
답변:
판매금액(sale_amount)이 높다고 해서 반드시 수익성이 높다고 판단할 수는 없습니다.
sale_amount는 할인만 반영된 매출액일 뿐 제품 원가와 각종 판매·유통 비용이 제외되지 않았기 때문에, 고매출 제품이라도 제조원가율이 높거나 프로모션·병원입찰 할인, 물류비·영업비 부담이 크면 실제 이익(마진)은 낮을 수 있습니다.
정확한 수익성 판단을 위해서는 다음 추가 데이터가 필요합니다.
- 제품별 매출원가(COGS) 및 제조·매입 단가 (매출총이익 및 매출총이익률 산출)
- 채널·유형별 판매관리비, 판촉비, 물류·냉장보관비(주사제 등), 온라인 수수료 (영업이익 산출)
- 정가 대비 실제 할인액·리베이트·판매장려금 내역 (할인 정책의 수익 영향 분석)
- 제품별 반품률, 유효기간 폐기 손실, 거래처별 미수금 회수율 및 대손 비용 (실질 현금흐름·순수익 검증)

===============================================================================
*/

/*
[제출 전 확인]
[x] 부서 및 제품 기준으로 집계했다.
[x] 부서별 순위를 윈도우 함수로 계산하고 동점은 동일 순위로 처리했다.
[x] 윈도우 함수 계산 후 3위 이내 제품을 추출했다.
[x] 판매 비중의 분모는 상위 제품만이 아닌 부서 전체 판매금액이다.
[x] 출력 컬럼, 반올림 및 정렬 조건을 충족했다.
[x] 실제 지표를 근거로 해석하고 활용 조건과 한계를 설명했다.
[x] 실행 결과 또는 화면 캡처와 SQL 파일을 GitHub에 제출했다.
*/
