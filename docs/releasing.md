# 새 버전 배포하기

이 프로젝트의 업데이트 주소는 [최신 릴리스의 appcast.xml](https://github.com/kungbi/better-touch-vim/releases/latest/download/appcast.xml)입니다. 버전마다 서명한 XML과 ZIP을 같은 GitHub 릴리스에 첨부합니다. 공개한 파일을 교체하려면 빌드 번호와 버전을 올려 새로 배포하세요.

## 준비

- Apple Silicon 맥, Xcode 또는 Command Line Tools, Python 3, GitHub CLI가 필요합니다. GitHub CLI는 저장소에 릴리스를 만들 수 있는 계정으로 인증하세요.
- ZIP과 업데이트 목록 서명에는 macOS 키체인의 `kungbi.better-touch-vim` 계정에 저장한 Sparkle 키가 필요합니다. 개인 키를 Git, 이슈 또는 릴리스에 넣지 마세요. 키체인 백업과 복구는 [Sparkle의 서명 안내](https://sparkle-project.org/documentation/#3-segue-for-security-concerns)를 따르세요. 키를 잃으면 현재 앱의 업데이트 경로를 유지하기 어렵습니다.
- 포크를 배포하려면 본인 전용 번들 ID, 키, 피드 URL, 패키징 스크립트의 계정과 저장소 주소 및 관련 테스트를 먼저 변경하세요.
- Sparkle 서명은 앱 내 업데이트를 검증합니다. 현재 앱은 로컬 서명하며 Apple Developer ID 서명과 공증은 별도로 진행해야 합니다.

## 이 Mac에서 같은 인증서로 서명하기

기본 빌드는 임시 서명을 사용합니다. 로그인 키체인에 코드 서명용 인증서와 개인 키가 있다면 `~/.config/vim-apps/codesign.sha1`에 인증서의 40자리 SHA-1 지문만 한 줄로 저장하세요. PomoVim도 이 파일을 사용합니다. 지문은 인증서를 선택하는 값입니다. 개인 키는 키체인에 보관하세요.

- 설정된 경우 빌드 시 앱 ID와 서명 인증서로 앱을 식별합니다. 지정한 키로 서명할 수 없으면 빌드가 중단됩니다. 패키징도 같은 인증서인지 확인합니다.
- 서명 방식을 처음 바꾸면 **손쉬운 사용** 권한을 한 번 다시 승인해야 할 수 있습니다. 다음 버전에도 같은 인증서를 사용하세요. `codesign -d -r- "Better Touch Vim.app"`에서 앱 ID와 인증서 지문을 확인할 수 있습니다.
- 자체 서명은 Apple 공증을 제공하지 않습니다. Sparkle의 업데이트 ZIP과 XML 서명에는 기존 Sparkle 키를 계속 사용합니다.

## 패키징

1. `Info.plist`에서 표시 버전 `CFBundleShortVersionString`과 **정수** 빌드 번호 `CFBundleVersion`을 모두 올립니다. Sparkle은 빌드 번호로 새 버전을 판단합니다.
2. `releases/표시버전.md`에 릴리스 노트를 작성합니다. 목록에 그대로 포함되므로 공개해도 되는 내용만 씁니다.
3. 프로젝트 루트에서 다음 명령을 실행합니다.

```sh
zsh build.sh
zsh scripts/package.sh
```

마지막에 출력된 `dist/v버전-임의문자` 경로를 아래의 `out`에 지정합니다. 로컬 테스트는 임시 복사본 두 개와 루프백 서버를 사용합니다. 현재 빌드는 최신으로, 직전 빌드는 업데이트 대상으로 판정해야 합니다.

```sh
out="dist/v버전-임의문자"
zsh scripts/test-feed.sh "$out"
```

## 게시 및 확인

소스와 노트를 검토해 커밋하고 해당 커밋을 GitHub에 푸시합니다. 아래 명령은 현재 커밋에 릴리스 태그를 만듭니다. 이미 게시한 태그를 재사용하지 마세요.

```sh
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
(cd "$out" && shasum -a 256 -c SHA256SUMS)
gh release create "v$version" --repo kungbi/better-touch-vim --target "$(git rev-parse HEAD)" \
  --latest --title "Better Touch Vim $version" --notes-file "releases/$version.md" \
  "$out/BetterTouchVim-$version.zip" "$out/appcast.xml" "$out/SHA256SUMS"
zsh scripts/test-feed.sh "$out" --live
```

실제 앱 메뉴에서 **업데이트 확인…**을 한 번 더 확인하세요. 서명 뒤에는 XML이나 ZIP을 직접 편집하면 검증에 실패합니다. 자세한 내용은 [Sparkle 배포 문서](https://sparkle-project.org/documentation/publishing/)를 참고하세요.
