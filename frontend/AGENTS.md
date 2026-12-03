# Project Guidelines & Agent Rules

## 1. 프론트엔드 디자인 시스템 기본 준수 규칙 (Mandatory)

모든 프론트엔드 UI/UX 개발, 스타일링, 마크업 및 컴포넌트 구현 작업 시 **프로젝트 루트의 [`DESIGN.md`](./DESIGN.md)에 정의된 규격과 디자인 토큰을 기본(Default)으로 엄격히 적용**해야 합니다.

### 핵심 원칙
- **단일 디자인 소스 (Single Source of Truth)**: 프론트엔드와 관련된 색상, 폰트, 여백, 곡률, 컴포넌트 구조는 임의로 생성하지 않고 반드시 [`DESIGN.md`](./DESIGN.md)의 정의를 따릅니다.
- **안티 슬롭(Anti-Slop) & 높은 완성도**: `design-taste-frontend` 스킬의 지침을 유지하며, generic한 AI 템플릿 스타일(보라색/인디고 그라디언트, 다크 메쉬, 임의의 글래스모피즘 등)을 지양하고 [`DESIGN.md`](./DESIGN.md)의 따뜻하고 정제된 컨슈머 마켓플레이스 미학(Airbnb Design Language)을 구현합니다.

---

## 2. 디자인 토큰 적용 가이드 ([DESIGN.md](./DESIGN.md) 요약)

### 🎨 컬러 시스템 (Colors)
- **Primary / Brand**: `#ff385c` (Rausch - 핵심 CTA, 검색 버튼, 레이팅 등 주요 포인트)
  - Active: `#e00b41` / Disabled: `#ffd1da` / Error: `#c13515`
- **Text & Ink**:
  - Ink (Primary text): `#222222`
  - Body: `#3f3f3f`
  - Muted: `#6a6a6a` / Muted Soft: `#929292`
- **Canvas & Surface**:
  - Canvas (기본 배경): `#ffffff` (깨끗한 화이트 캔버스)
  - Surface Soft: `#f7f7f7` / Surface Strong: `#f2f2f2`
- **Borders & Dividers**:
  - Hairline: `#dddddd` / Hairline Soft: `#ebebeb`
  - Border Strong: `#c1c1c1`

### ✍️ 타이포그래피 (Typography)
- **Font Family**: `'Airbnb Cereal VF', Circular, -apple-system, system-ui, Roboto, 'Helvetica Neue', sans-serif`
- **가중치 및 스케일**:
  - 핀테크/엔터프라이즈의 무거운 700+ 헤비 웨이트 대신 **400(Regular) ~ 600(Semi-bold)** 중심의 절제되고 편안한 웨이트 사용
  - Display 헤드라인은 과도하게 크지 않은 20px~28px 범위 적용
  - 타이포그래피 볼륨보다 여백(Whitespace)과 고화질 시각 요소를 신뢰하는 레이아웃 구성

### 📐 라운딩 및 곡률 (Border Radius)
- **부드럽고 인간적인 지오메트리**:
  - 검색 바, 필터 필, 배지: `rounded.full` (9999px)
  - 카드 (Property/Product Card): `rounded.lg` (~14px)
  - 버튼/컨테이너: `rounded.md` (~8px) 또는 Pill 형태
  - 바디 그리드를 제외하고 날카로운 직각(Hard corner) 지양

### 📏 여백 및 레이아웃 (Spacing & Layout)
- 넉넉하고 정돈된 여백 시스템 (`2xs: 4px`, `xs: 8px`, `sm: 12px`, `md: 16px`, `lg: 24px`, `xl: 32px`, `2xl: 48px`, `3xl: 64px`) 준수
- 통일된 패딩 및 일관된 카드 간격 유지

### 🧩 컴포넌트 규격 (Components)
- 버튼, 입력 필드, 검색 바, 모달, 내비게이션 바 등 컴포넌트 작성 시 [`DESIGN.md`](./DESIGN.md)의 `components` 명세를 사전 점검 후 일치시킬 것.

---

## 3. 프론트엔드 작업 시 상시 체크리스트
1. **토큰 참조 확인**: 사용할 컬러/스타일이 [`DESIGN.md`](./DESIGN.md)에 등록된 토큰인지 확인했는가?
2. **Tailwind / CSS 일관성**: 임의의 하드코딩된 HEX 코드나 클래스 대신 프로젝트 디자인 토큰과 매핑되어 있는가?
3. **디자인 톤앤매너**: 화이트 캔버스 기반의 깔끔하고 따뜻한 여백과 명확한 대비를 갖추었는가?

---

## 4. iOS 앱 테스트 및 검증 환경 기본 규격 (Mandatory)
- **기본 테스트 타겟 기기**: **iPhone 17** (`platform=iOS Simulator,name=iPhone 17`)
- 에이전트의 모든 iOS 빌드 검증, 시뮬레이터 실행, UI 레이아웃 점검 및 스크린샷 캡처 시 반드시 **iPhone 17** 환경을 기본(Default)으로 적용합니다.

