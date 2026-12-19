# Contributing to Chaldea

## Developing

### Flutter Version

Make sure your flutter version is compatible with the version used in production. Check the deploy workflow for [web](./.github/workflows/deploy-web.yml) and [Github Release](./.github/workflows/deploy-github-release.yml).

### Bundled Report

Before running or building Flutter on a fresh checkout, set up the [Web views toolchain](./web_views/README.md) and run `pnpm --dir web_views run build:report` from the repository root. The command generates the report HTML consumed by Flutter. CI generates the same asset for tests and releases.

### macOS 로컬 릴리스 빌드

프로젝트에 지정된 개발팀 인증서가 없는 Mac에서 직접 실행할 때 사용하는 절차다. 임시 Xcode 설정으로 이번 빌드에만 로컬 서명을 적용한다. 빌드 후에는 앱 샌드박스 등 릴리스 권한을 유지하면서 Hardened Runtime 옵션 없이 앱을 다시 서명한다. 배포용 앱은 정식 인증서와 배포용 보안 설정을 사용한다.

기존에 실행 중인 개발용 앱을 닫고 Flutter, Xcode와 웹 보고서 도구가 준비된 상태에서 저장소 루트에서 실행한다.

```sh
(
  set -eu
  app="$PWD/build/macos/Build/Products/Release/Chaldea.app"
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

매번 빌드 후 재서명하고 새로 열린 창이 유지되는지 확인한다. `open`의 성공이나 서명 검증만으로는 앱 기동을 확인할 수 없다. 같은 이름의 설치본과 구분하려면 `ps -axo pid,etime,comm | grep '[R]elease/Chaldea.app/Contents/MacOS/Chaldea'`로 실행 경로를 확인한다.

창이 열리기 전에 종료되면 `~/Library/Logs/DiagnosticReports/Chaldea-*.ips`의 최신 기록을 확인한다. `DYLD`가 `FlutterMacOS.framework` 로드 실패와 `different Team IDs`를 함께 기록했다면 앱에 프레임워크가 있어도 서명 검사에서 차단된 것이다. `codesign -dv --verbose=4`로 해당 앱을 검사해 서명 플래그에 `adhoc,runtime`이 함께 남았는지 확인하고 위 재서명 단계부터 다시 실행한다.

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
