# Chaldea-Advanced

Chaldea-Advanced는 Fate/Grand Order 플레이어를 위한 [Chaldea](https://github.com/chaldea-center/chaldea)의 비공식 포크입니다. 원본의 서번트·개념예장 도감, 육성 및 주회 계획, 모의 전투 기능을 유지하면서 한국어 표시와 퀘스트 검색, 인연작 편성을 개선했습니다.

## 원본 앱과 달라진 점

비교 기준은 이 저장소에 병합한 [Chaldea 2.6.3+993](https://github.com/chaldea-center/chaldea/tree/c27d714f34d5a3a109b1aa458626b860fb63f224)입니다.

### 한국어 표시

- 앱 언어를 한국어로 설정하면 개념예장 필터의 입수 경로, 효과 대상, 카드 종류 등 29개 선택지가 한국어로 표시됩니다. 게임 데이터의 우선 언어를 바꿔도 이 선택지는 한국어로 유지됩니다.
- 메뉴에 ‘인연작 계산’, ‘인연 보너스’, ‘클래스 스코어’, ‘로스트룸’ 등의 한국어 이름을 적용했습니다. 재료 상세에서는 이미 쓴 수량과 앞으로 필요한 수량을 ‘누적 사용량’과 ‘필요 수량’으로 구분합니다. 가지고 있는 개념예장과 커맨드 코드의 상태는 ‘계약자’ 대신 ‘보유’로 표시합니다.
- 재료 탭 이름은 게임 데이터의 번역 우선순위를 따릅니다. 한국어를 우선하면 일반·그랜드 클래스 스코어의 보드 이름도 한국어로 표시됩니다. 좁은 화면에서는 진행률이 이름 아래에 표시됩니다.

### 인연작 자동 편성

- **개념예장 (보유)** 필터를 켜면 도감에 보유로 표시한 예장만 종류별로 최대 한 장씩 자동 배정합니다. 인연 보너스는 도감에 기록한 최대 해방(풀돌) 여부에 따라 계산합니다.
- 이 필터를 켜고 예장을 한 칸에 직접 고정하면 나머지 칸에는 같은 예장을 자동으로 넣지 않습니다. 서포트 예장은 별도로 계산하므로 본인과 같은 예장을 쓸 수 있습니다.
- 결과 목록이나 상세 정보를 열어도 프로필에 미등록 서번트의 육성 기록이 생기지 않습니다.

### 칼데아 게이트와 프리 퀘스트

- **막간의 이야기·강화 퀘스트** 에서 퀘스트명, 서번트 이름, 별명, 도감 번호로 검색할 수 있습니다. 보유 여부, 서번트 필터, 스킬·보구 강화 조건을 함께 적용하면 전체 목록 중 몇 건이 일치하는지도 확인할 수 있습니다.
- **어드밴스드 퀘스트** 에서는 퀘스트명으로 검색할 수 있습니다.
- **프리 퀘스트 계산기** 의 계획·효율 탭에서 뒤로 가기를 누르면 펼쳐 둔 퀘스트가 먼저 접힙니다. 한 번 더 누르면 ‘필요 수량’ 탭으로 돌아가고, 그다음에 계산기가 닫힙니다.

### 전투 시뮬레이터

- 내 편 서번트를 서번트 목록과 같은 아이콘으로 표시합니다. 편성 칸과 설정 창, 전투 화면과 기록, 저장한 편성, 인연작 편성 화면에 적용됩니다. 전투에 쓰는 단계는 편성 칸과 팀 카드의 아이콘 위에 ‘4재림’처럼 표시하며, 아이콘을 바꿔도 전투 단계는 바뀌지 않습니다.
- 퀘스트가 지정한 지원 서번트와 변신한 서번트는 현재 단계의 그림으로 표시합니다. 전투 도중 변신했다가 원래 모습으로 돌아오면 아이콘도 돌아옵니다. 공유 팀 목록과 보구 피해 계산기의 표시는 원본과 같습니다.

### macOS 창

창 크기와 위치를 기억해 다음 실행 때 그대로 엽니다. 전체 화면은 기억하지 않으며, 저장할 때 쓰던 모니터가 없으면 현재 화면 안에 보이도록 엽니다.

### 백업과 계정 보고서

- GitHub 백업 화면의 토큰 생성 버튼이 저장소를 골라 권한을 주는 토큰(fine-grained token) 화면을 엽니다. **Repository access** 에서 백업 저장소만 선택하고 **Contents** 권한을 **Read and write** 로 설정하세요.
- Windows와 Linux에서 브라우저로 여는 계정 보고서는 임시 폴더에 HTML 파일로 저장됩니다. 원본과 달리 새 보고서를 만들 때 같은 계정의 7일 지난 보고서 파일을 지웁니다.

### 모바일 광고 제거

Android의 GitHub·Google Play·F-Droid 빌드와 iOS 빌드에서 광고 SDK를 제거했습니다. 앱 시작 화면, 홈, 소환 시뮬레이터의 광고 표시와 광고 설정 메뉴도 제거했습니다. 웹 시작 페이지에서도 Google 광고 스크립트를 제거했습니다.

### 자동 전송과 문의 기능 제거

- 자동 오류 보고와 사용 분석을 제거했습니다. 오류는 기기 안의 로그 파일에만 기록합니다. 웹 시작 페이지의 Cloudflare·Baidu·Google 분석 스크립트도 제거했습니다.
- 동의가 필요한 기능이 없어져 개인정보 동의 창을 표시하지 않습니다. Android ID도 더는 읽지 않습니다. 이미 저장된 기기 ID는 그대로 사용합니다.
- 문의 화면과 메뉴를 제거했습니다. 팀 공유 목록의 신고 기능은 유지합니다. 신고 본문에는 팀과 퀘스트 정보, 팀 작성자, 사유가 들어가며 로그인한 경우 사용자 이름도 들어갑니다. 기기 정보와 로그는 넣지 않습니다.
- 비밀번호 찾기 화면의 개발자 문의 항목을 제거했습니다. 기기 인증에 쓰는 현재 기기의 ID는 같은 화면에서 확인하고 복사할 수 있습니다.

다음 통신은 남아 있습니다.

- 도감, 게임 데이터, 이미지, 원격 설정, 업데이트를 받을 때 해당 서버에 IP 주소가 노출됩니다.
- 로그인, 서버 백업, 팀 게시·조회·신고, 이미지 인식, 게임 계정 연동을 사용하면 필요한 자료를 해당 서버로 보냅니다. 로그인한 상태에서는 앱을 시작할 때 로그인 토큰을 갱신할 수 있습니다.
- 로그인, 팀 공유, 이미지 인식처럼 원본 Chaldea 운영사의 앱 서버를 이용하는 요청에는 기기 ID, 앱 버전, 언어, 운영체제가 함께 전달됩니다. 일본·북미 게임 계정의 자동 로그인에서는 게임 계정 번호도 전달됩니다.

### 이전 버전의 자동 오류 보고와 인증 정보

이전 버전의 자동 오류 보고를 통해 앱에 저장한 인증 정보가 원본 Chaldea 운영사 서버로 전송됐을 수 있습니다. 소스 코드에서 확인한 가능성이며, 실제로 유출된 사례를 확인한 것은 아닙니다.

- **전송될 수 있던 정보:** 오류 보고에 설정 전체가 첨부됐습니다. 여기에는 GitHub 백업 토큰, Chaldea 로그인 토큰, 게임 자동 로그인 인증값이 들어갈 수 있습니다. GitHub 토큰은 순서를 뒤집어 Base64로 바꾼 값이라 쉽게 되돌릴 수 있습니다.
- **해당 기간:** 원본의 2023년 6월 3일 커밋 [`1d9bd1c0e`](https://github.com/chaldea-center/chaldea/commit/1d9bd1c0e0eac7e243d20cc0ab23924029a90d94)부터입니다. 2026년 10월 31일 커밋 [`4301cdbe4`](https://github.com/chaldea-center/chaldea/commit/4301cdbe45612ab9a2cd520af30318615c9f7c90) 전까지는 동의 확인이 작동하지 않았습니다. 그 뒤에는 개인정보 처리에 동의하고 오류 보고를 켠 경우에 해당합니다. 이 커밋 전후의 앱 버전 표기가 같으므로 버전 번호만으로는 해당 여부를 판단할 수 없습니다.
- **해당 사용자:** 위 정보를 앱에 저장하고, 디버그가 아닌 빌드를 온라인에서 사용하다가 보고 대상인 내부 오류가 발생한 사용자입니다. 원본 Chaldea와 이번 변경 전의 Chaldea-Advanced가 모두 해당합니다.
- **변경 내용:** Chaldea-Advanced에서 자동 오류 보고 기능을 제거했습니다. 앱을 업데이트해도 이미 전송된 자료는 지워지지 않습니다.

해당할 수 있다면 다음 순서로 조치하세요.

1. [GitHub 토큰 설정](https://github.com/settings/tokens)에서 앱에 저장했던 토큰을 폐기합니다.
2. [GitHub 보안 기록](https://github.com/settings/security-log)에서 모르는 활동이 있는지 확인합니다.
3. GitHub 백업을 계속 쓰려면 앱의 GitHub 백업 화면에서 토큰 생성 버튼을 눌러 백업 저장소 하나만 접근할 수 있는 새 토큰을 만듭니다.
4. Chaldea 비밀번호를 변경합니다.
5. 원본 앱을 계속 사용한다면 앱 설정에서 오류 보고를 끕니다. 커밋 `4301cdbe4` 이전에 만든 빌드에는 이 설정이 없거나, 꺼도 적용되지 않습니다.

게임 자동 로그인 인증값을 무효화하는 방법은 확인하지 못했습니다.

## 다운로드

[Chaldea-Advanced Releases](https://github.com/CielSeventh/Chaldea-Advanced/releases)에서 원하는 버전의 **Assets** 를 열고 운영체제에 맞는 파일을 선택하세요. 배포 파일 이름은 `Chaldea-Advanced-버전-`으로 시작합니다.

| 운영체제 | 파일 이름 끝부분 | 비고 |
| --- | --- | --- |
| macOS | `-macos.dmg` | 임시 서명(ad-hoc)을 사용합니다. Apple Developer ID 서명과 공증이 없어 Gatekeeper가 실행을 차단할 수 있습니다. |
| Windows x64 | `-windows.zip` | 모든 파일을 같은 폴더에 압축 해제하세요. |
| Linux x64 | `-linux.tar.gz` | 실행 파일과 함께 제공되는 라이브러리도 필요합니다. |
| Android | `-android.apk` | Chaldea Advanced 전용 키로 서명한 릴리스에만 포함됩니다. |

웹 버전과 iOS 설치 파일은 배포하지 않습니다.

### 버전과 업데이트

`v2.6.3-001`은 원본 Chaldea 2.6.3을 반영한 Advanced의 첫 빌드입니다. 앱 정보의 `2.6.3 (001)`은 Advanced 버전이고, `Based on Chaldea 2.6.3 (993)`은 원본의 버전과 호환 빌드 번호입니다. 같은 원본 버전에서도 Advanced 번호가 올라가면 새 업데이트로 인식합니다.

앱은 원본이 아닌 이 저장소의 릴리스에서 새 버전을 확인합니다. 앱 정보의 **업데이트 확인** 으로 직접 확인할 수 있고, **자동 업데이트** 를 켜 두면 앱을 시작할 때 주기적으로 확인합니다.

- **Windows·Linux** 에서는 앱이 파일을 내려받은 뒤 확인을 거쳐 프로그램을 교체하고 다시 시작합니다.
- **macOS** 에서는 새 버전 알림을 눌러 릴리스 페이지를 연 뒤 DMG를 받아 설치합니다.
- **Android** 에서는 새 버전 알림에서 APK를 받아 설치합니다. F-Droid용 빌드는 새 버전을 자동으로 확인하지 않고 릴리스 페이지만 엽니다.

### 원본 Chaldea와 함께 사용하기

Android, macOS, iOS에서 원본 **Chaldea** 를 지우지 않고 **Chaldea Advanced** 를 별도 앱으로 설치할 수 있습니다. 원본의 ID는 `cc.narumi.chaldea`, Advanced의 ID는 `com.cielseventh.chaldeaadvanced`입니다.

- **Android** 에서는 GitHub 릴리스의 APK를 설치하세요. F-Droid용 빌드는 ID 끝에 `.fdroid`가 붙습니다.
- **macOS** 에서는 DMG 안의 `Chaldea Advanced.app`을 응용 프로그램 폴더에 복사하세요. 기존 `Chaldea.app`은 그대로 두세요.
- **iOS** 는 설치 파일을 배포하지 않습니다. 실기기용으로 직접 빌드하려면 Xcode에서 앱과 위젯의 서명을 설정하고, 두 대상에 같은 App Group(`group.com.cielseventh.chaldeaadvanced.shared`)을 등록해야 합니다.

두 앱의 프로필과 설정은 기기에 따로 저장됩니다. 원본이나 기존 ID를 쓰던 Advanced에서 데이터를 옮기려면 이전 앱에서 전체 백업 파일을 내보낸 뒤 새 앱에서 복원하세요. **전체 복원은 새 앱의 기존 데이터를 덮어씁니다.** 복원 결과를 확인할 때까지 이전 앱과 백업 파일을 보관하세요.

## 빌드 출처 검증

설치 전에 다운로드한 파일이 **이 저장소의 해당 버전** 에서 만들어졌는지 확인할 수 있습니다. 압축을 풀거나 DMG를 열기 전에 원본 파일로 검사하세요.

1. [GitHub CLI](https://cli.github.com/) 최신 버전을 설치하고 `gh auth login`으로 GitHub에 로그인합니다.
2. 파일을 받은 폴더에서 아래 두 명령을 실행합니다. 예시의 `v2.6.3-001`과 파일 이름을 실제 릴리스 태그와 파일 이름으로 바꾸세요. 두 번째 명령의 `refs/tags/` 뒤에도 같은 태그를 넣습니다.

```sh
gh release verify-asset v2.6.3-001 Chaldea-Advanced-v2.6.3-001-macos.dmg --repo CielSeventh/Chaldea-Advanced
gh attestation verify Chaldea-Advanced-v2.6.3-001-macos.dmg --repo CielSeventh/Chaldea-Advanced --signer-workflow CielSeventh/Chaldea-Advanced/.github/workflows/deploy-github-release.yml --source-ref refs/tags/v2.6.3-001 --deny-self-hosted-runners
```

첫 번째 명령은 GitHub에 게시된 릴리스 파일과 일치하는지 확인합니다. 두 번째 명령은 GitHub가 제공하는 러너에서 해당 태그의 [배포 워크플로](./.github/workflows/deploy-github-release.yml)가 생성한 빌드 증명을 확인합니다. 특정 커밋까지 확인하려면 두 번째 명령 끝에 `--source-digest`와 릴리스의 **빌드 커밋** 링크에서 확인한 40자리 커밋 해시를 추가하세요.

두 명령이 모두 성공해야 합니다. 실패하면 설치를 보류하고 저장소, 태그, 파일 이름을 다시 확인하세요. GitHub가 자동 생성하는 **Source code** 압축 파일과 수동 테스트 빌드에는 위 절차를 적용할 수 없습니다.

파일이 손상됐는지만 확인하려면 같은 릴리스의 `SHA256SUMS`에서 파일 이름을 찾고 아래 명령의 결과와 비교하세요.

| 환경 | 명령 예시 |
| --- | --- |
| macOS | `shasum -a 256 Chaldea-Advanced-v2.6.3-001-macos.dmg` |
| Windows PowerShell | `Get-FileHash .\Chaldea-Advanced-v2.6.3-001-windows.zip -Algorithm SHA256` |
| Linux | `sha256sum Chaldea-Advanced-v2.6.3-001-linux.tar.gz` |



## 소스에서 실행하기

[개발 환경 안내](./CONTRIBUTING.md)와 [웹 보고서 빌드 안내](./web_views/README.md)에 따라 Flutter, Node.js, pnpm을 준비하세요. 새로 복제한 저장소에서는 Flutter 앱이 사용하는 보고서 HTML을 먼저 생성해야 합니다.

저장소 루트에서 다음 명령을 실행하면 macOS에서 앱을 시작할 수 있습니다.

```sh
pnpm --dir web_views install --frozen-lockfile
pnpm --dir web_views run build:report
flutter pub get
flutter run -d macos
```

로컬 빌드도 [pubspec.yaml](./pubspec.yaml)의 원본 버전과 [advanced_build.txt](./advanced_build.txt)의 Advanced 번호를 자동으로 읽습니다. Flutter의 버전 옵션은 기본값으로 두세요.

## 원본 프로젝트와 라이선스

원본 앱을 개발하고 번역해 주신 [Chaldea 기여자 여러분](./CONTRIBUTORS)께 감사드립니다. 원본의 공통 기능과 사용법은 [Chaldea 공식 문서](https://docs.chaldea.center/)에서 확인할 수 있습니다. 공식 문서와 앱 스토어에서 제공하는 설치 파일은 원본 Chaldea용입니다.

- 원본 프로젝트와 데이터 출처는 [Chaldea의 감사의 글](https://github.com/chaldea-center/chaldea/blob/c27d714f34d5a3a109b1aa458626b860fb63f224/README.md#acknowledgements)에서 확인할 수 있습니다.
- 이 저장소의 소스 코드는 [GNU AGPL v3.0](./LICENSE)을 따릅니다.
