# Contributing to Chaldea

## Developing

### Flutter Version

Use the Flutter version specified in [pubspec.yaml](./pubspec.yaml). The [release workflow](./.github/workflows/deploy-github-release.yml) uses this version on all platforms.

### Bundled Report

Before running or building Flutter on a fresh checkout, set up the [Web views toolchain](./web_views/README.md) and run `pnpm --dir web_views run build:report` from the repository root. The command generates the report HTML consumed by Flutter. CI generates the same asset for tests and releases.

### GitHub Releases 운영

- **Actions → Release → Run workflow** 는 선택한 커밋에서 테스트와 데스크톱 3종 패키징만 수행합니다. 결과는 7일 동안 해당 실행의 Artifacts에서 받을 수 있습니다. 수동 실행은 Android 서명 키에 접근하거나 릴리스를 만들지 않습니다.
- **정식 빌드** 는 `v2.6.3-001` 같은 태그를 푸시할 때 시작합니다. 일반 브랜치 푸시는 검사만 실행합니다. 웹 앱과 iOS는 배포 대상에서 제외하며 앱에 포함하는 보고서 HTML은 매번 새로 생성합니다.
- **버전 관리** 시 [pubspec.yaml](./pubspec.yaml)의 `version`에는 원본 값인 `2.6.3+993`을 유지합니다. 새 릴리스마다 [advanced_build.txt](./advanced_build.txt)의 `ADVANCED_BUILD_NUMBER = 1`에서 숫자만 올립니다. 원본 버전이 바뀌어도 번호는 계속 증가합니다. 예를 들어 원본 `2.6.4+994`에 Advanced 빌드 `2`를 적용하면 태그는 `v2.6.4-002`입니다.
- **로컬 빌드** 와 Actions 모두 기본 Flutter 명령을 사용합니다. `--build-name`과 `--build-number`를 생략해야 Flutter가 편성 공유와 서버 요청에 쓸 원본 정보를 전달합니다. Android, iOS와 위젯, macOS, Windows, Linux 패키지에는 Advanced 번호를 적용합니다. 번호를 바꾼 뒤에는 앱을 중지하고 다시 빌드하세요.
- **공개 전 검토** 단계에서는 Releases의 초안을 열고 태그가 가리키는 커밋과 본문에 기록된 커밋이 일치하는지 확인합니다. 빌드 로그와 첨부 파일, `SHA256SUMS`, [빌드 출처](./README.md#빌드-출처-검증)를 대조하고 각 플랫폼에서 실행을 확인한 뒤 정식 최신 릴리스로 직접 공개하세요. `gh release verify-asset`은 공개 후 사용할 수 있습니다. Immutable Releases를 켜면 공개한 파일과 태그가 잠기므로 수정판은 새 버전으로 배포합니다.

#### Android 서명

`Settings → Environments → android-release`에서 배포 대상을 `v*.*.*-*` **태그** 로 제한하고 아래 네 값을 Environment secrets에 등록합니다. 이 포크 전용 키를 사용하고 안전한 별도 장소에 백업하세요. 사용자 업데이트에는 같은 서명 키가 필요합니다.

| 이름 | 값 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | JKS 또는 PKCS12 키 저장소를 한 줄의 Base64로 인코딩한 값 |
| `ANDROID_KEY_ALIAS` | 배포 키 별칭 |
| `ANDROID_STORE_PASSWORD` | 키 저장소 암호 |
| `ANDROID_KEY_PASSWORD` | 배포 키 암호 |

네 값이 모두 없으면 APK를 제외합니다. 일부만 등록했거나 서명·검증에 실패하면 초안 생성을 중단합니다. 네 값을 등록한 뒤 새 버전 태그부터 APK를 포함합니다. 빌드용 임시 키로 만든 패키지는 게시하지 않으며, GitHub용 APK만 배포 키로 다시 서명합니다. F-Droid APK와 Play AAB는 빌드 검사에만 사용합니다.

### macOS 로컬 릴리스 빌드

프로젝트에 지정된 개발팀 인증서가 없는 Mac에서 직접 실행할 때 사용하는 절차다. 임시 Xcode 설정으로 이번 빌드에만 로컬 서명을 적용한다. 빌드 후에는 앱 샌드박스 등 릴리스 권한을 유지하면서 Hardened Runtime 옵션 없이 앱을 다시 서명한다. 현재 포크의 DMG도 같은 임시 서명을 사용하며 Apple 공증은 받지 않는다. Developer ID 서명과 공증을 도입할 때는 배포용 보안 설정을 별도로 적용한다.

기존에 실행 중인 개발용 앱을 닫고 Flutter, Xcode와 웹 보고서 도구가 준비된 상태에서 저장소 루트에서 실행한다.

```sh
(
  set -eu
  app="$PWD/build/macos/Build/Products/Release/Chaldea Advanced.app"
  config_dir=$(mktemp -d)
  trap 'rm -f "$config_dir/local.xcconfig" && rmdir "$config_dir"' EXIT
  cat > "$config_dir/local.xcconfig" <<'EOF'
CODE_SIGN_STYLE = Manual
CODE_SIGN_IDENTITY = -
DEVELOPMENT_TEAM =
PROVISIONING_PROFILE_SPECIFIER =
EOF

  pnpm --dir web_views run build:report
  test -s res/web/chaldea-report.html
  flutter pub get
  XCODE_XCCONFIG_FILE="$config_dir/local.xcconfig" flutter build macos --release --no-pub

  codesign --force --sign - --entitlements macos/Chaldea/Release.entitlements --timestamp=none "$app"
  codesign --verify --deep --strict "$app"
  cmp res/web/chaldea-report.html "$app/Contents/Frameworks/App.framework/Resources/flutter_assets/res/web/chaldea-report.html"
  open -n "$app"
)
```

매번 빌드 후 재서명하고 새로 열린 창이 유지되는지 확인한다. `open`의 성공이나 서명 검증만으로는 앱 기동을 확인할 수 없다. 같은 이름의 설치본과 구분하려면 `ps -axo pid,etime,comm | grep '[R]elease/Chaldea Advanced.app/Contents/MacOS/Chaldea Advanced'`로 실행 경로를 확인한다.

창이 열리기 전에 종료되면 `~/Library/Logs/DiagnosticReports/Chaldea Advanced-*.ips`의 최신 기록을 확인한다. `DYLD`가 `FlutterMacOS.framework` 로드 실패와 `different Team IDs`를 함께 기록했다면 앱에 프레임워크가 있어도 서명 검사에서 차단된 것이다. `codesign -dv --verbose=4`로 해당 앱을 검사해 서명 플래그에 `adhoc,runtime`이 함께 남았는지 확인하고 위 재서명 단계부터 다시 실행한다.

### Formatting

```sh
sh ./scripts/format.sh
```

It will sort imports and format dart codes. The line width is 120, configured by `formatter.page_width` in [analysis_options.yaml](./analysis_options.yaml). You might need to configure your IDE with proper settings.

Comments on imports may be messed up because of sorting imports.

### Update Json Models

```sh
sh ./scripts/build_runner.sh
```

Mainly for `JsonSerializable`, build config can be found at [build.yaml](./build.yaml).


## Code Style

### Avoid using `var` and `dynamic`

- [Flutter Style Guide](https://github.com/flutter/flutter/wiki/Style-guide-for-Flutter-repo#avoid-using-var-and-dynamic)

Specified type or `final` is preferred.
