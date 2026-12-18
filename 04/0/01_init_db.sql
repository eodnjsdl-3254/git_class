-- 대문자 그대로 생성할 경우
CREATE DATABASE "PHRMCY_CMPN"
    WITH 
    OWNER = postgres
    ENCODING = 'UTF8'
    -- LC_COLLATE = 'en_US.UTF-8' -- 윈도우 환경이거나 에러 발생 시 'C' 또는 'ko_KR.UTF-8'로 변경
    -- LC_CTYPE = 'en_US.UTF-8'   -- 윈도우 환경이거나 에러 발생 시 'C' 또는 'ko_KR.UTF-8'로 변경
    TEMPLATE = template0;

-- public 스키마가 없을 경우 대비하여 생성
-- CREATE SCHEMA IF NOT EXISTS public;

-- 최고 관리자(postgres)에게 public 스키마의 모든 권한 부여
GRANT ALL ON SCHEMA public TO postgres;
GRANT ALL ON ALL TABLES IN SCHEMA public TO postgres;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO postgres;

-- 기본 검색 경로(search_path)를 public으로 명시적 설정
ALTER DATABASE "PHRMCY_CMPN" SET search_path TO public;