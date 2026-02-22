# GitHub에 올리는 방법

로컬 커밋까지 완료되었습니다. 아래 순서로 GitHub에 푸시하세요.

## 1. GitHub에서 새 저장소 만들기

1. [GitHub](https://github.com) 로그인
2. 우측 상단 **+** → **New repository**
3. Repository name: `yutnori` (또는 원하는 이름)
4. **Public** 선택
5. **"Add a README file"** 등은 체크하지 말고 **Create repository** 클릭

## 2. 터미널에서 원격 추가 후 푸시

프로젝트 폴더(`yutnori`)에서 실행:

```bash
# 원격 저장소 추가 (본인 아이디와 저장소 이름으로 수정)
git remote add origin https://github.com/본인아이디/yutnori.git

# 푸시
git push -u origin main
```

SSH를 쓰는 경우:

```bash
git remote add origin git@github.com:본인아이디/yutnori.git
git push -u origin main
```

이후에는 수정 후 `git add .` → `git commit -m "메시지"` → `git push` 로 올리면 됩니다.
