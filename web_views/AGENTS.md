# 읽기 전용 계정 보고서

이 디렉터리는 앱과 공유 페이지가 함께 쓰는 `chaldea-report`를 만든다. 루트의 `web/`은 Flutter 본체 진입점이다. 기본 보고서를 유지하고 Flutter 웹에 iframe 통신을 추가하지 않는다.

## 작업 전 승인

- 새 개발 환경 구성, 의존성 추가, 공유 디자인 변수·공용 부품 API 변경, 새 ARB 키, 앱 연결 확대·기본 진입 변경·클릭 연동, 운영 도메인·경로·배포 설정 변경은 먼저 사용자 승인을 받는다.
- 공유 디자인 변수, 자료 필드·전송 형식, 추가 인증 자료·암호화 매개변수, 운영 URL 경로를 바꿀 때는 승인과 버전 구분이 모두 필요하다. 구버전 링크의 판독 여부를 확인한다.
- 새 디자인은 실제 그림과 비식별 예제로 검토를 마친 뒤 제품 화면에 적용한다. 어두운 테마와 일괄 스크린샷은 따로 승인받는다. 이 디렉터리의 커밋 시점은 사용자가 결정한다.

## 화면과 디자인

- Vite·React·TypeScript, CSS Modules, 공통 디자인 변수와 직접 그린 SVG를 쓴다. 자체 스타일을 강제하는 UI·차트 패키지를 도입하지 않는다. 코드 주석은 기본적으로 영어, 프로젝트 안내는 한국어로 쓴다.
- `src/components`의 보고서 부품을 조합한다. 새 기본 부품은 공용 부품으로 먼저 만들고 실제 사용 변형을 미리보기에서 확인한다. 기존에 허용된 기본 역할은 `PageShell`, `Section`, `Card`, `Stat`, `Chart`, `Badge`, `RecordRow`, `Hero`, `Footer`다. 구현에 없는 이름의 부품을 가져오지 않는다.
- 밝은 테마가 기본이다. 색상·간격·모서리·글자 크기·그림자는 공통 변수를 쓴다. `page-theme.css`에서는 강조색, 대표 영역 배경과 질감, 차트 팔레트를 조정한다. 테마 정의 밖의 색상 리터럴, 임의 글자 크기와 그림자, `!important`를 추가하지 않는다.
- `master.figure`·`master.face`, 배너, `spotImage`, `svts[].image`의 상태 일러스트와 고정 도구 아이콘을 활용한다. 큰 일러스트를 작은 아이콘이나 글자로만 대체하지 않는다. `stats.fate-go.top`은 원칙만 참고하고 배치·코드·소재·색·서체를 복제하지 않는다.
- 세 배치는 같은 계정 자료의 강조점을 바꾼다. 계정 전체 수치와 연도별 수치를 섞지 않는다. `ja, zh, zh_Hant, en, ko`만 지원하며 언어 선택은 화면에만 적용한다. 공용 문구는 ARB 허용 목록에서 가져오고 전용 문구는 `src/i18n/messages/`에서 관리한다.

## 자료와 통신

- `fixtures/chaldea-report.example.json`은 합성 또는 비식별 자료만 쓴다. `fixtures/`와 `archive/`를 추적하지 않는다. 실사용자 자료·원문 친구 코드·계정 `userId`·기기 정보를 넣지 않는다. 친구 코드는 길이를 유지해 가리고 개별 카드의 `userSvtId`와 계정 ID를 구별한다. 원본 기록은 공개 URL에 넣지 않는다.
- Dart 출력과 같은 필드명을 유지한다. 모든 입력은 `ReportData.parse`로 검사하고 React 텍스트 노드로 출력한다. `dangerouslySetInnerHTML`을 쓰지 않는다. 자료별 그림 주소는 `imageUrl` 검사를 거치고 고정 도구와 직업 아이콘은 `src/catalog`의 ID를 사용한다.
- 로컬 HTML은 `chaldea-payload`에 평문 JSON을 Base64URL로 넣는다. 공유 링크는 `/view/chaldea-report/#v=1&kid=k1&d=…` 형태다. UTF-8 JSON → gzip → AES-256-GCM 순서로 처리하고 난수 12바이트와 암호문, 태그 16바이트를 이어 Base64URL로 만든다. 추가 인증 자료는 `chaldea|v=1|kid=k1|page=chaldea-report`다. `lang`은 본문에 둔다. 공개된 키이므로 접근 제한을 보장할 수 없다.
- Android·iOS·macOS의 내장 보기에서 `ChaldeaReport`는 배치 변경을 알리고 `ChaldeaAssets`는 이미지 캐시를 조회한다. 5초 안에 응답이 없거나 저장된 이미지가 없으면 직접 요청으로 돌아간다. 자료를 삽입한 HTML에서는 `chaldeaReportCapture`를 등록해 앱이 긴 JPEG를 읽을 수 있게 한다. Windows의 외부 HTML은 앱이 이 함수를 호출할 수 없으므로 채널 없이도 표시해야 한다. 삽입 자료가 없는 일반 브라우저에서는 새 탭으로 JPEG를 열고 팝업을 열 수 없으면 원래 페이지에 저장 링크를 표시한다. 항목별 상세 이동은 `data-route` 표지만 유지하고 승인 전 이벤트나 사용자 정의 주소 호출을 추가하지 않는다.

## 빌드와 확인

Node 설정·설치·출력은 이 디렉터리에 둔다. 아래 명령은 `web_views/`에서 실행한다. 기존 설치가 준비된 환경에서는 설치 단계를 생략한다.

```sh
nvm use
pnpm install --frozen-lockfile
pnpm run lint
pnpm run typecheck
node --test tests/report-share.test.mjs
pnpm run build
cmp dist/chaldea-report.html ../res/web/chaldea-report.html
```

- `pnpm run dev:report`로 미리보기를 열고 수동 번역 갱신은 `pnpm run i18n:export`를 사용한다. `vite-plugin-singlefile`이 페이지별 HTML을 만든다. `../res/web/*.html`은 생성 결과이므로 직접 수정하지 않는다. 예제 포함 빌드를 앱에 넣지 않는다.
- 디자인 반복 작업은 브라우저 하나와 배치 하나로 확인한다. 배치 오류 조사와 최종 확인에서는 Chromium·WebKit 양쪽과 세 배치를 살핀다. 필요한 장면만 캡처한다.
- 다섯 언어, 그림 누락, 잘못된 공유 주소, 좁은 폭, 배치 저장 후 재시작을 확인한다. 변경 내용·이유·검증 결과와 확인하지 못한 플랫폼을 구분해 보고한다.
