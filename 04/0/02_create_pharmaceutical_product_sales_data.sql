/*
===============================================================================
02. 제약회사 제품판매 원본 데이터 테이블 생성 SQL (PostgreSQL / DBeaver)
===============================================================================

[목적]
- '제약회사_제품판매_데이터.csv' 파일을 DBeaver에서 Import하기 전에
  원본(Staging) 테이블 구조를 먼저 생성합니다.
- 이 테이블 생성 및 CSV Import 완료 후, 제공된
  'Part0 제약회사 제품판매데이터 관계형테이블 준비.sql' 파일을
  처음부터 끝까지 실행하면 아래 5개 관계형 테이블이 생성·적재됩니다.
    1. product_groups     : 제품군 정보
    2. products           : 제품 정보
    3. sales_departments  : 영업부서 정보
    4. customers          : 거래처 정보
    5. sales              : 판매 거래 정보

[설계 기준]
- DBMS : PostgreSQL
- 인코딩 : UTF-8 권장 (CSV 원본이 UTF-8 with BOM이며 PostgreSQL 표준 인코딩)
- 테이블명 : public."제약회사_제품판매_데이터"
          (Part 0 SQL이 FROM public."제약회사_제품판매_데이터" 를 직접 참조)
- 컬럼명 : CSV 헤더명 그대로 사용 (PostgreSQL 대소문자 유지를 위해 큰따옴표 사용)
          (Part 0 SQL이 "SaleID", "ProductGroupID" 등 원본 대소문자 컬럼명을 참조)
- 데이터 타입 : 컬럼정의서, 실제 CSV 500행 데이터 범위, Part 0 타겟 타입을 모두 반영
             * 반품 거래(10건)의 Quantity, SaleAmount는 음수이므로 음수 허용

[실행 순서]
1. 본 SQL 파일(02.create_pharmaceutical_product_sales_data.sql) 전체 실행
2. DBeaver에서 public."제약회사_제품판매_데이터" 테이블에
   '제약회사_제품판매_데이터.csv' Import (인코딩: UTF-8, Header: 첫 줄 컬럼명 사용)
3. 'Part0 제약회사 제품판매데이터 관계형테이블 준비.sql' 처음부터 끝까지 실행
===============================================================================
*/

SELECT current_database();

-- 기존 원본 테이블이 있다면 초기화 (최초 실행 시에도 오류 없이 통과)
DROP TABLE IF EXISTS public."제약회사_제품판매_데이터";

-- 원본 통합 CSV 적재용 테이블 생성
CREATE TABLE public."제약회사_제품판매_데이터" (
    "SaleID"            VARCHAR(20)     PRIMARY KEY,
    "SaleDate"          DATE            NOT NULL,
    "ProductGroupID"    VARCHAR(10)     NOT NULL,
    "ProductGroupName"  VARCHAR(100)    NOT NULL,
    "ProductID"         VARCHAR(10)     NOT NULL,
    "ProductName"       VARCHAR(150)    NOT NULL,
    "DosageForm"        VARCHAR(50),
    "Indication"        VARCHAR(150),
    "StandardUnitPrice" INTEGER         CHECK ("StandardUnitPrice" >= 0),
    "SalesDeptID"       VARCHAR(10)     NOT NULL,
    "SalesDeptName"     VARCHAR(100)    NOT NULL,
    "SalesRegion"       VARCHAR(50),
    "ManagerName"       VARCHAR(50),
    "CustomerID"        VARCHAR(10)     NOT NULL,
    "CustomerName"      VARCHAR(150)    NOT NULL,
    "CustomerType"      VARCHAR(50),
    "CustomerRegion"    VARCHAR(50),
    "CreditGrade"       VARCHAR(5),
    "SalesType"         VARCHAR(50)     NOT NULL,
    "SalesChannel"      VARCHAR(50),
    "Quantity"          INTEGER,        -- 정상 판매는 양수, 반품은 음수
    "UnitPrice"         INTEGER         CHECK ("UnitPrice" >= 0),
    "DiscountRate"      NUMERIC(6, 4)   CHECK ("DiscountRate" >= 0 AND "DiscountRate" <= 1),
    "SaleAmount"        INTEGER,        -- 정상 판매는 양수, 반품은 음수
    "PaymentMethod"     VARCHAR(50),
    "PaymentStatus"     VARCHAR(50)
);

-- 테이블 및 컬럼 주석 (컬럼정의서 기준)
COMMENT ON TABLE public."제약회사_제품판매_데이터" IS '제약회사 제품 판매 통합 원본 데이터 (CSV Import용)';

COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SaleID"            IS '판매 고유번호 (각 판매·반품 거래를 구분하는 고유 식별자)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SaleDate"          IS '판매일자 (거래 발생 날짜)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."ProductGroupID"    IS '제품군 ID (제품군 구분 코드)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."ProductGroupName"  IS '제품군명 (순환기계·소화기계 등 제품 분류명)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."ProductID"         IS '제품 ID (제품 구분 코드)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."ProductName"       IS '제품명 (판매된 의약품 명칭)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."DosageForm"        IS '제형 (정제·캡슐·주사제 등 제품 형태)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."Indication"        IS '주요 적응증 (제품의 주요 치료 목적)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."StandardUnitPrice" IS '기준 단가 (제품 마스터에 정의된 기준 단가, 원)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SalesDeptID"       IS '영업 부서 ID (영업 부서 구분 코드)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SalesDeptName"     IS '영업 부서명 (판매 담당 조직 명칭)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SalesRegion"       IS '영업 담당 권역 (영업 부서 담당 권역)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."ManagerName"       IS '부서장명 (영업 부서 책임자 이름)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."CustomerID"        IS '거래처 ID (병원·약국·도매상 등 구분 코드)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."CustomerName"      IS '거래처명 (거래 발생 거래처 명칭)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."CustomerType"      IS '거래처 유형 (종합병원·병원·의원·약국·의약품도매상)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."CustomerRegion"    IS '거래처 지역 (거래처 위치 지역)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."CreditGrade"       IS '신용 등급 (거래처 결제 신뢰도 등급: A/B/C)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SalesType"         IS '판매 유형 (정상판매·프로모션·병원입찰·반품)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SalesChannel"      IS '판매 채널 (병원영업·도매·온라인)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."Quantity"          IS '판매 수량 (판매는 양수, 반품은 음수)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."UnitPrice"         IS '실제 판매 단가 (거래 적용 제품 단가, 원)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."DiscountRate"      IS '할인율 (예: 0.10 = 10%)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."SaleAmount"        IS '판매 금액 (수량·단가·할인율이 반영된 거래 금액, 반품은 음수)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."PaymentMethod"     IS '결제 방법 (계좌이체·법인카드·외상거래)';
COMMENT ON COLUMN public."제약회사_제품판매_데이터"."PaymentStatus"     IS '결제 상태 (결제완료·미결제·부분결제)';

-- 생성 확인 (컬럼 구조 확인)
SELECT
    ordinal_position,
    column_name,
    data_type,
    character_maximum_length,
    numeric_precision,
    numeric_scale,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = '제약회사_제품판매_데이터'
ORDER BY ordinal_position;


/*
===============================================================================
[참고] 영문 비약어 테이블명 버전 (선택 참고용 - 실행하지 않음)
- Part 0 SQL은 public."제약회사_제품판매_데이터" 를 참조하므로
  과제 진행 시에는 위의 한글 테이블명을 그대로 사용해야 합니다.
- 별도로 영문 비약어 테이블명이 필요할 경우 아래 구조를 참고할 수 있습니다.
===============================================================================

CREATE TABLE public.pharmaceutical_product_sales_data (
    "SaleID"            VARCHAR(20)     PRIMARY KEY,
    "SaleDate"          DATE            NOT NULL,
    "ProductGroupID"    VARCHAR(10)     NOT NULL,
    "ProductGroupName"  VARCHAR(100)    NOT NULL,
    "ProductID"         VARCHAR(10)     NOT NULL,
    "ProductName"       VARCHAR(150)    NOT NULL,
    "DosageForm"        VARCHAR(50),
    "Indication"        VARCHAR(150),
    "StandardUnitPrice" INTEGER         CHECK ("StandardUnitPrice" >= 0),
    "SalesDeptID"       VARCHAR(10)     NOT NULL,
    "SalesDeptName"     VARCHAR(100)    NOT NULL,
    "SalesRegion"       VARCHAR(50),
    "ManagerName"       VARCHAR(50),
    "CustomerID"        VARCHAR(10)     NOT NULL,
    "CustomerName"      VARCHAR(150)    NOT NULL,
    "CustomerType"      VARCHAR(50),
    "CustomerRegion"    VARCHAR(50),
    "CreditGrade"       VARCHAR(5),
    "SalesType"         VARCHAR(50)     NOT NULL,
    "SalesChannel"      VARCHAR(50),
    "Quantity"          INTEGER,
    "UnitPrice"         INTEGER         CHECK ("UnitPrice" >= 0),
    "DiscountRate"      NUMERIC(6, 4)   CHECK ("DiscountRate" >= 0 AND "DiscountRate" <= 1),
    "SaleAmount"        INTEGER,
    "PaymentMethod"     VARCHAR(50),
    "PaymentStatus"     VARCHAR(50)
);
*/
