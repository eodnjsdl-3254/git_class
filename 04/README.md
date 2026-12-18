# SQL & 데이터베이스 통합 개인과제 — 제약회사 제품 판매 데이터 분석

PostgreSQL과 DBeaver 환경에서 제약회사 제품 판매 통합 CSV 데이터를 관계형 데이터베이스로 정규화(Part 0)하고, 조건 조회·집계·JOIN·서브쿼리(Part 1 ~ 3)를 거쳐 분석용 View 구성 및 정합성 검증(Part 4), 윈도우 함수 기반 영업부서·제품별 판매 실적 분석(Part 5 ~ 6)을 수행한 결과물입니다.

---

## 목차

- [1. 실행 환경 및 공통 분석 기준](#1-실행-환경-및-공통-분석-기준)
- [2. 디렉터리 구조 및 실행 순서](#2-디렉터리-구조-및-실행-순서)
- [3. Part 4. 판매 실적 분석을 위한 데이터셋 구성 및 검증](#3-part-4-판매-실적-분석을-위한-데이터셋-구성-및-검증)
- [4. Part 5. 윈도우 함수를 활용한 영업부서 및 제품별 판매 실적 분석](#4-part-5-윈도우-함수를-활용한-영업부서-및-제품별-판매-실적-분석)
- [5. Part 6. 윈도우 함수를 활용한 영업부서별 판매 상위 제품 분석](#5-part-6-윈도우-함수를-활용한-영업부서별-판매-상위-제품-분석)
- [6. Part 0 ~ Part 3 사전 준비 및 선행 과제 요약](#6-part-0--part-3-사전-준비-및-선행-과제-요약)

---

## 1. 실행 환경 및 공통 분석 기준

| 항목 | 내용 |
| --- | --- |
| **DBMS / Tool** | PostgreSQL (Encoding: `UTF8`) / DBeaver |
| **데이터베이스 / 스키마** | `"PHRMCY_CMPN"` / `public` |
| **원본 데이터** | `제약회사_제품판매_데이터.csv` (총 500행, 26컬럼) |
| **관계형 테이블** | `product_groups`(6), `products`(30), `sales_departments`(7), `customers`(50), `sales`(500) |
| **공통 분석 기간** | `2025-04-01` 이상, `2025-07-01` 미만 (2025년 2분기) |
| **공통 필터 조건** | `sales_type <> '반품'` (반품 제외, 결제 상태 제한 없음, 할인 반영 `sale_amount` 사용) |

---

## 2. 디렉터리 구조 및 실행 순서

모든 `.sql` 파일은 아래 번호 순서대로 위에서부터 끝까지 바로 실행할 수 있도록 작성되어 있습니다.

| 순서 | Part | SQL 파일 | 주요 내용 |
| :---: | :---: | --- | --- |
| 1 | Part 0 | [01_init_db.sql](./0/01_init_db.sql) | DB(`PHRMCY_CMPN`, UTF-8) 생성 및 `public` 스키마 권한·`search_path` 설정 |
| 2 | Part 0 | [02_create_pharmaceutical_product_sales_data.sql](./0/02_create_pharmaceutical_product_sales_data.sql) | CSV Import용 원본 테이블(`public."제약회사_제품판매_데이터"`) 생성 및 주석 설정 |
| 3 | Part 1 | [part1_sales_management_target_transactions.sql](./1/part1_sales_management_target_transactions.sql) | 2025년 2분기 영업관리 대상 거래(50만 원 이상) 조회 및 `BETWEEN`·`EXPLAIN ANALYZE` 비교 |
| 4 | Part 2 | [part2_product_and_sales_department_performance.sql](./2/part2_product_and_sales_department_performance.sql) | 제품별·영업부서별 판매 실적 집계 및 비교 (`GROUP BY`, `HAVING`) |
| 5 | Part 3 | [part3_above_average_sales_analysis.sql](./3/part3_above_average_sales_analysis.sql) | JOIN과 서브쿼리를 활용한 평균 초과 우수 거래 분석 |
| 6 | **Part 4** | [part4_sales_analysis_dataset_and_validation.sql](./4/part4_sales_analysis_dataset_and_validation.sql) | **5개 테이블 JOIN 기반 `base_sales` View 생성 및 5단계 정합성 검증** |
| 7 | **Part 5** | [part5_window_function_department_sales_analysis.sql](./5/part5_window_function_department_sales_analysis.sql) | **윈도우 함수(`AVG`, `SUM`) 기반 부서 평균 대비 개별 거래 실적·비중 분석** |
| 8 | **Part 6** | [part6_top_products_by_sales_department.sql](./6/part6_top_products_by_sales_department.sql) | **`DENSE_RANK` 및 윈도우 `SUM` 기반 영업부서별 상위 3개 제품·집중도 분석** |

---

## 3. Part 4. 판매 실적 분석을 위한 데이터셋 구성 및 검증

- **SQL 파일**: [4/part4_sales_analysis_dataset_and_validation.sql](./4/part4_sales_analysis_dataset_and_validation.sql)
- **목표**: `sales`를 기준으로 `products`, `product_groups`, `customers`, `sales_departments` 5개 테이블을 결합하여 `base_sales` View를 구성하고, 거래 누락·중복·NULL·금액 일치 여부를 검증합니다.

### 3-1. 문제 4-1 주요 SQL 코드

```sql
SET search_path TO public;

-- 1) base_sales View 생성 (5개 테이블 결합, 2025년 2분기, 반품 제외, 14개 컬럼)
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

-- 2) View 조회 및 정렬 (sale_date 오름차순, sale_id 오름차순)
SELECT
    sale_id, sale_date, product_id, product_name, product_group_name,
    sales_dept_id, sales_dept_name, customer_name, customer_type,
    customer_region, sales_type, quantity, sale_amount, payment_status
FROM base_sales
ORDER BY
    sale_date ASC,
    sale_id ASC;
```

### 3-2. 데이터셋 정합성 검증 결과 요약

| 검증 항목 | 검증 SQL 기준 | 실행 결과 | 판정 |
| --- | --- | --- | :---: |
| **검증 1. 결합 전 거래 건수** | `sales` (2분기, 반품 제외) `COUNT(*)` | `140`건 | 정상 |
| **검증 2. 결합 후 거래 건수** | `base_sales` `COUNT(*)` | `140`건 | 누락 없음 |
| **검증 3. 전체 행 수 vs 고유 `sale_id`** | `COUNT(*)` vs `COUNT(DISTINCT sale_id)` | `140` / `140` (차이 `0`) | 중복 없음 |
| **검증 4. 주요 5개 컬럼 NULL 건수** | `product_name`, `product_group_name`, `customer_name`, `sales_dept_name`, `sale_amount` | 모두 `0`건 | 결측 없음 |
| **검증 5. 결합 전후 판매금액 합계** | `sales` `SUM(sale_amount)` vs `base_sales` `SUM(sale_amount)` | `164,379,915` / `164,379,915` (차이 `0`) | 금액 일치 |

### 3-3. 실행 화면 캡처

#### 1) `base_sales` View 생성 및 정렬 조회
![Part 4 View 생성 결과](./img/41_CREATE_VIEW_SALES_ANALYZE_RESULT.png)
![Part 4 View 정렬 조회 결과](./img/42_SELECT_VIEW_SALES_ANALYZE_RESULT.png)

#### 2) 정합성 검증 1 ~ 5 실행 결과
![Part 4 검증 1 결합 전 거래 건수](./img/43_SELECT_JOIN_COUNT_SALES_ANALYZE_RESULT.png)
![Part 4 검증 2 결합 후 거래 건수](./img/44_AFTER_JOIN_COUNT_SALES_ANALYZE_RESULT.png)
![Part 4 검증 3 전체 행 수와 고유 sale_id 비교](./img/45_COMPARE_ID_COUNT_SALES_ANALYZE_RESULT.png)
![Part 4 검증 4 주요 컬럼 NULL 건수 확인](./img/46_COMPARE_COUNT_SALES_ANALYZE_RESULT.png)
![Part 4 검증 5 결합 전후 판매금액 합계 비교](./img/47_COMPARE_AMOUNT_SALES_ANALYZE_RESULT.png)

### 3-4. 필수 설명 및 검증 판단 근거

1. **각 JOIN 키 선택 이유 (PK/FK 관계 중심)**
   - `sales.product_id = products.product_id`: `sales`(FK) → `products`(PK) 연결로 제품 정보 결합
   - `products.product_group_id = product_groups.product_group_id`: `sales`에 `product_group_id`가 없으므로 `products`(FK) → `product_groups`(PK) 계층 연결
   - `sales.customer_id = customers.customer_id`: `sales`(FK) → `customers`(PK) 연결로 거래처 정보 결합
   - `sales.sales_dept_id = sales_departments.sales_dept_id`: `sales`(FK) → `sales_departments`(PK) 연결로 영업부서 정보 결합
   - 모든 결합이 자식 FK에서 부모 PK로의 다대일(`N:1`) 매칭이므로 1건의 거래가 여러 행으로 증폭되지 않습니다.
2. **`INNER JOIN` 선택 이유와 분석 목적 적합성**
   - DB 스키마에서 `sales`의 `product_id`, `sales_dept_id`, `customer_id`와 `products`의 `product_group_id`는 모두 `NOT NULL` 및 `FOREIGN KEY` 제약으로 참조 무결성이 강제되어 있습니다.
   - 모든 거래가 유효한 마스터 레코드와 매칭되므로 결측 없는 분석용 View(`base_sales`) 구성에 `INNER JOIN`이 적합하며, 실제 검증에서도 결합 전후 건수 동일(`140`건) 및 NULL `0`건이 확인되었습니다.
3. **반품 제외 이유와 반품 포함 시 판매금액의 의미**
   - 반품 거래는 수량과 금액이 음수로 기록되므로, 2분기 판매 규모·부서 평균·제품별 비중 및 순위 분석(Part 5 ~ 6)에 포함하면 평균과 비중이 왜곡됩니다.
   - 반품 제외 합계(`164,379,915`원)는 **총판매금액(Gross Sales)**이며, 2분기 반품 3건(`-1,161,700`원)을 포함한 합계(`163,218,215`원)는 반품 취소액을 차감한 **순판매금액(Net Sales)**을 의미합니다.
4. **실제 검증 수치 기반 누락·중복 여부 판단**
   - 결합 전(`140`건) = 결합 후(`140`건)로 **거래 누락 없음**, 전체 행 수(`140`) = 고유 `sale_id`(`140`)로 **중복 없음**, 5개 핵심 컬럼 NULL 모두 `0`건, 결합 전후 판매금액 합계 `164,379,915`원(차이 `0`원)으로 **데이터 정합성이 완전히 확보**되었습니다.

---

## 4. Part 5. 윈도우 함수를 활용한 영업부서 및 제품별 판매 실적 분석

- **SQL 파일**: [5/part5_window_function_department_sales_analysis.sql](./5/part5_window_function_department_sales_analysis.sql)
- **목표**: `base_sales`의 개별 거래 행(`140`건)을 유지하면서 `AVG()`, `SUM()` 윈도우 함수로 부서 평균·전체 판매금액·평균 대비 차이·거래 비중 및 평균 초과 여부를 분석합니다.

### 4-1. 문제 5-1 주요 SQL 코드

```sql
SET search_path TO public;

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
```

### 4-2. 영업부서별 핵심 지표 요약

| 부서 ID | 영업부서명 | 거래 건수 | 평균 초과 | 평균 미만 | 부서 평균 판매금액 | 부서 전체 판매금액 | 최대 단일거래 비중 | 미결제/부분결제(건 / 금액) |
| :---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `D05` | 충청영업팀 | 15 | 4 | 11 | **1,560,650.13** | 23,409,752 | 17.40% | 3건 / 4,585,480 |
| `D04` | 호남영업팀 | 26 | 9 | 17 | 1,326,575.65 | **34,490,967** | 11.87% | 5건 / 4,268,168 |
| `D03` | 영남영업팀 | 25 | 12 | 13 | 1,283,179.64 | 32,079,491 | 10.31% | 2건 / 1,827,644 |
| `D01` | 수도권병원1팀 | 21 | 10 | 11 | 1,191,503.86 | 25,021,581 | 13.81% | 6건 / 4,397,590 |
| `D07` | 온라인사업팀 | 25 | 9 | 16 | 1,085,739.28 | 27,143,482 | 11.21% | 4건 / 2,499,625 |
| `D02` | 수도권병원2팀 | 12 | 5 | 7 | 1,028,289.75 | 12,339,477 | **19.98%** | 2건 / 1,876,735 |
| `D06` | 강원영업팀 | 16 | 7 | 9 | **618,447.81** | **9,895,165** | 19.08% | 6건 / 4,508,941 |

- **행 수 검증**: `base_sales`(`140`행) = 윈도우 분석 결과(`140`행), `row_count_diff = 0` (`평균 초과` 56건, `평균 미만` 84건, `평균 동일` 0건)

### 4-3. 실행 화면 캡처

![Part 5-1 개별 거래의 영업부서 평균 대비 판매 실적 분석](./img/51_SELECT_SALES_PRODUCT_AVG_RESULT.png)
![Part 5 행 수 비교 검증 결과](./img/52_SELECT_SALES_COMPARE_ROWS_COUNT_RESULT.png)
![Part 5 부서별 핵심 지표 요약 결과](./img/53_SELECT_PRODUCT_GROUP_ANALYZE_RESULT.png)

### 4-4. 비즈니스 지표 해석 및 필수 설명

1. **평균 거래 판매금액 최고·최저 부서**
   - 최고 부서: **충청영업팀(`D05`)** — 평균 `1,560,650.13`원 (15건, 전체 `23,409,752`원)
   - 최저 부서: **강원영업팀(`D06`)** — 평균 `618,447.81`원 (16건, 전체 `9,895,165`원)
   - 충청영업팀은 강원영업팀 대비 건당 평균 판매금액이 약 `2.52`배 높습니다.
2. **선택 부서의 최고 판매 비중 거래와 의미 (`D05` 충청영업팀)**
   - 충청영업팀 최고 비중 거래는 `S20250315`(`2025-06-20`, 인펙트주, `4,074,000`원)로 단일 거래 1건이 부서 전체 판매금액(`23,409,752`원)의 **`17.40%`**를 차지합니다.
   - 충청영업팀은 전체 15건 중 `평균 초과`가 4건뿐이고 11건이 `평균 미만`이며, 상위 3건의 비중 합계만 `44.12%`에 달해 소수 대형 거래에 대한 의존도와 실적 변동 리스크가 큰 구조임을 보여줍니다.
3. **평균 거래 판매금액 1위 부서 vs 전체 판매금액 1위 부서 (거래 건수 관점)**
   - 평균 1위인 충청영업팀(`D05`, `1,560,650.13`원)은 거래 건수가 `15`건에 그쳐 전체 판매금액은 `23,409,752`원(7개 부서 중 **5위**)입니다.
   - 반면 전체 판매금액 1위는 **호남영업팀(`D04`, `34,490,967`원)**으로 평균은 `1,326,575.65`원(2위)이지만 거래 건수가 `26`건으로 가장 많아 총매출 1위를 기록했습니다. (2위 영남영업팀도 `25`건, `32,079,491`원)
4. **평균 및 전체 판매금액만으로 성과를 평가할 때의 한계**
   - **소수 대형 거래에 의한 평균 왜곡**: 충청영업팀(평균 초과 4/15건)이나 수도권병원2팀(최대 단일 거래 비중 `19.98%`)처럼 소수 고액 거래가 평균을 끌어올릴 수 있습니다.
   - **수금 리스크 미반영**: 충청영업팀(`4,585,480`원, 3건), 강원영업팀(`4,508,941`원, 6건) 등 미결제·부분결제 비중이 매출 총액에는 드러나지 않습니다.
   - **수익성·반품률 누락**: 할인율, 제품 원가(마진), 반품 발생 규모가 반영되지 않습니다.
   - **시장 여건 및 투입 자원 차이 미고려**: 담당 권역 규모, 영업 인원, 거래처 수 차이를 함께 고려해야 공정한 성과 평가가 가능합니다.

---

## 5. Part 6. 윈도우 함수를 활용한 영업부서별 판매 상위 제품 분석

- **SQL 파일**: [6/part6_top_products_by_sales_department.sql](./6/part6_top_products_by_sales_department.sql)
- **목표**: `GROUP BY`로 부서별·제품별 판매금액 합계를 구한 뒤, `DENSE_RANK()`와 윈도우 `SUM()`으로 부서 전체 매출 대비 판매 비중을 계산하고 각 부서 상위 3개 제품(`21`행)을 추출합니다.

### 5-1. 문제 6-1 주요 SQL 코드

```sql
SET search_path TO public;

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
```

### 5-2. 부서별 1위 제품·집중도 및 복수 부서 공통 Top 3 요약

#### 1) 부서별 1위 제품 및 상위 3개 제품 집중도

| 부서 ID | 영업부서명 | 취급 제품 수 | 1위 제품 | 1위 판매금액 | 1위 비중 | Top 3 누적 비중 |
| :---: | --- | ---: | --- | ---: | ---: | ---: |
| `D07` | 온라인사업팀 | 16 | `P004` 리피다운정 20mg | 7,622,472 | **28.08%** | **55.90%** |
| `D02` | 수도권병원2팀 | 11 | `P010` 프로바이오캡슐 | 2,995,655 | 24.28% | 52.63% |
| `D03` | 영남영업팀 | 14 | `P027` 글루코밸런스정 | 6,620,504 | 20.64% | 44.11% |
| `D06` | 강원영업팀 | 15 | `P004` 리피다운정 20mg | 1,887,600 | 19.08% | 46.41% |
| `D05` | 충청영업팀 | 12 | `P020` 인펙트주 | 4,074,000 | 17.40% | 49.39% |
| `D01` | 수도권병원1팀 | 17 | `P020` 인펙트주 | 3,455,625 | 13.81% | 34.78% |
| `D04` | 호남영업팀 | 17 | `P020` 인펙트주 | 4,092,915 | 11.87% | 32.65% |

#### 2) 복수 부서 Top 3 공통 진입 제품

| 제품 ID | 제품명 | 진입 부서 수 | 진입 부서 및 순위 |
| :---: | --- | :---: | --- |
| `P004` | 리피다운정 20mg | **4개** | `D03` 영남(2위), `D04` 호남(3위), `D06` 강원(1위), `D07` 온라인(1위) |
| `P020` | 인펙트주 | **3개** | `D01` 수도권병원1팀(1위), `D04` 호남(1위), `D05` 충청(1위) |
| `P011` | 브레스온흡입액 | **2개** | `D02` 수도권병원2팀(2위), `D06` 강원(2위) |

### 5-3. 실행 화면 캡처

![Part 6-1 영업부서별 판매 상위 3개 제품 분석](./img/61_SELECT_GROUP_DEPT_PRODUCT_SALE_RESULT.png)
![Part 6 부서별 1위 비중 및 상위 3개 제품 집중도 요약](./img/62_SELECT_GROUP_DEPT_PRODUCT_COUNT_RESULT.png)
![Part 6 복수 부서 Top 3 공통 진입 제품 현황](./img/63_SELECT_TOP3_DEPT_PRODUCT_RESULT.png)

### 5-4. 비즈니스 지표 해석 및 필수 설명

1. **각 영업부서별 판매금액 1위 제품**
   - 위 요약표와 같이 `P020` 인펙트주(수도권병원1팀·호남·충청), `P004` 리피다운정 20mg(강원·온라인), `P010` 프로바이오캡슐(수도권병원2팀), `P027` 글루코밸런스정(영남)이 각 부서 1위를 차지했습니다.
2. **복수 부서 상위권 공통 제품과 판매 특성**
   - **`P004` 리피다운정 20mg**(4개 부서 Top 3): 기준 단가 `28,600`원에 2분기 9건·656개(총 `17,145,700`원)가 정상판매·프로모션·병원입찰 전 유형에서 고르게 판매되는 전사 범용 주력 품목입니다.
   - **`P020` 인펙트주**(3개 부서 모두 1위): 거래 건수는 4건(328개)으로 적지만 기준 단가가 `48,500`원으로 최고가여서 소수 거래만으로 부서 1위에 오르는 고단가 임팩트형 제품입니다.
   - **`P011` 브레스온흡입액**(2개 부서 2위): 기준 단가 `35,400`원의 고단가 품목으로 4건(192개) 거래만으로 두 부서 상위권에 진입했습니다.
3. **1위 제품 판매 비중 최고 부서와 판매 집중도 해석**
   - **온라인사업팀(`D07`)**의 1위 제품(`P004` 리피다운정 20mg) 비중이 **`28.08%`**로 가장 높으며, Top 3 누적 비중도 **`55.90%`**로 7개 부서 중 집중도가 최고 수준입니다.
   - 반면 호남영업팀(1위 `11.87%`, Top 3 `32.65%`)과 수도권병원1팀(1위 `13.81%`, Top 3 `34.78%`)은 17개 제품에 매출이 고르게 분산되어 있습니다.
   - 집중도가 높은 부서는 주력 품목의 공급 차질·가격 인하·경쟁 심화 시 실적 타격이 크므로, 핵심 품목의 재고 안정화와 함께 포트폴리오 다각화 전략이 필요합니다.
4. **고매출 제품의 수익성 판단 한계와 필요한 추가 데이터**
   - `sale_amount`는 할인만 반영된 매출액일 뿐 원가와 비용이 차감되지 않았으므로 판매금액이 높다고 수익성이 높다고 단정할 수 없습니다.
   - 정확한 수익성 평가를 위해서는 **① 제품별 매출원가(COGS)·제조단가**, **② 채널·유형별 판관비·판촉비·물류/보관비·온라인 수수료**, **③ 정가 대비 실제 할인 손실 및 판매장려금**, **④ 반품률·폐기손실·미수금 대손율** 데이터가 추가로 필요합니다.

---

## 6. Part 0 ~ Part 3 사전 준비 및 선행 과제 요약

<details>
<summary><strong>Part 0. DB 생성, 원본 테이블 구축 및 5개 관계형 테이블 적재</strong></summary>

- SQL: [01_init_db.sql](./0/01_init_db.sql), [02_create_pharmaceutical_product_sales_data.sql](./0/02_create_pharmaceutical_product_sales_data.sql)
- 최종 적재 검증: `원본_제약회사_제품판매_데이터: 500`, `product_groups: 6`, `products: 30`, `sales_departments: 7`, `customers: 50`, `sales: 500`

![Part 0 원본 테이블 생성](./img/01_CREATE_RESULT.png)
![Part 0 테이블 및 컬럼 주석](./img/01_TABLE_COMMENT_RESULT.png)
![Part 0 원본 테이블 컬럼 구조 확인](./img/02_CREATE_CHECK_RESULT.png)
![Part 0 관계형 테이블 5개 생성](./img/02_CREATE_RELATIONAL_TABLE_RESULT.png)
![Part 0 관계형 테이블 데이터 분리 적재](./img/03_INSERT_DATA_RELATIONAL_TABLE_RESULT.png)
![Part 0 테이블별 행 수 검증](./img/04_INSERT_DATA_COUNT_RESULT.png)

</details>

<details>
<summary><strong>Part 1. 조건에 맞는 영업관리 대상 거래 조회</strong></summary>

- SQL: [part1_sales_management_target_transactions.sql](./1/part1_sales_management_target_transactions.sql)
- 요약: 2025년 2분기 반품 제외, `sale_amount >= 500000` 조건 적용 시 **106건** 조회 (`BETWEEN` 심화 쿼리 및 `EXPLAIN ANALYZE` 동일 결과 확인)

![Part 1 조건 조회 결과](./img/11_SALES_REVIEW_RESULT.png)
![Part 1 EXPLAIN ANALYZE 결과](./img/12_SALES_REVIEW_EXPLAIN_RESULT.png)

</details>

<details>
<summary><strong>Part 2. 제품별 및 영업 부서별 판매 실적 집계 및 비교</strong></summary>

- SQL: [part2_product_and_sales_department_performance.sql](./2/part2_product_and_sales_department_performance.sql)
- 요약: 제품별 30행(1위 `P004` 리피다운정 20mg `17,145,700`원), 부서별 7행(1위 `D04` 호남영업팀 `34,490,967`원), 심화 `HAVING >= 30,000,000` 2개 부서(`D04`, `D03`)

![Part 2 제품별 판매 실적 집계](./img/21_PRODUCT_SALES_RESULT.png)
![Part 2 영업 부서별 판매 실적 집계](./img/22_SALES_DEPARTMENTS_JOIN_RESULT.png)
![Part 2 HAVING 3천만원 이상 부서 조회](./img/24_SALES_DEPARTMENTS_PERFORMANCE_RESULT.png)

</details>

<details>
<summary><strong>Part 3. JOIN과 서브쿼리를 활용한 평균 초과 우수 거래 분석</strong></summary>

- SQL: [part3_above_average_sales_analysis.sql](./3/part3_above_average_sales_analysis.sql)
- 요약: 2025년 2분기 정상 거래 평균(`1,174,142.25`원) 초과 **60건** 조회 (선택 심화 `avg_sale_amount`, `difference_from_avg` 포함)

![Part 3 평균 초과 우수 거래 조회](./img/31_PRODUCT_CUSTOMER_JOIN_RESULT.png)
![Part 3 평균 대비 차이 포함 심화 조회](./img/32_PRODUCT_CUSTOMER_JOIN_AVG_RESULT.png)

</details>
