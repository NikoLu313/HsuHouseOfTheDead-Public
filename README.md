# 許氏鬼屋 · Hsu’s House of the Dead

**末班車到了。手別離開鍵盤。**

《許氏鬼屋》是一款用**許氏注音**打怪的繁體中文打字遊戲。按下詞牌上的第一個鍵，鎖定正往你走來的怪物。打完一個字，牠往後退一步。打完整個詞，牠才會倒下。輪到首領，牠會直接貼到眼前，等你在倒數結束前打完一句故事。

[**免費下載 v0.6.0 · Windows x64（ZIP）**](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/download/v0.6.0/HsuHouseOfTheDead-v0.6.0-win64.zip) · [版本說明與 SHA-256](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/tag/v0.6.0) · [看 v0.5.2 的 30 秒實機預告](media/station-trailer.mp4?raw=true)

解壓縮整個 ZIP，雙擊 `HsuHouseOfTheDead.exe`，再切到**英文輸入**。遊戲直接讀取鍵盤按鍵，不用安裝 Godot 或許氏輸入法。第一次玩可以先在首頁打開「操作說明」，看許氏鍵位對照表。

## v0.6.0 挑戰｜沉沒港灣能撐多久？

在首頁選「屍潮模式」，按 **7**。潛艇外的整座港口已經沉到海底，沉船旁的燈還亮著。盯緊從兩側走過來的怪，每張牌只要打一個字。

![沉沒港灣實機畫面，四張詞牌從海底船塢兩側逼近](media/sunken-harbor.png)

**打得又快又準，怪物會叫幫手。** 連續六個字達標，就有機會引來一波最多六隻增援。看到「增援來襲」時，留意哪一側先閃光。遊戲會依近期手速、準確率和每次擊退前還剩幾秒調整節奏，連續受傷時也會放慢。

九關都能點縮圖、按數字鍵 `1`～`9`，或用方向鍵選好再按 `Enter`。結算時可以看到自己撐了多久、擊退幾隻。選「重玩本關屍潮」就能留在同一關再拚一次。

![屍潮九關選單，左下角的 7 是沉沒港灣](media/horde-select.png)

## 先試著打出「波」

屍潮裡看到「B/P 波」時，兩種讀法都能選中同一隻怪。第一鍵就算進這個字，其他怪補位時也不會搶走目標。

| 讀法 | 依序按下 |
| --- | --- |
| ㄅㄛ | `B` → `H` → `空白` |
| ㄆㄛ | `P` → `H` → `空白` |

每個字都要用聲調鍵收尾。一聲按空白，二、三、四聲依序用 `D`、`F`、`J`，輕聲用 `S`。按錯時用 `Backspace` 退一鍵，按 `Esc` 暫停。

## 搭末班車，找回那張回程車票

選「開始遊戲」，從**末班車站**出發，穿過**古堡血月**，再潛入**深海沉城**。九關有 27 種小怪、九位關底首領，最後在無字印刷所迎戰三個終戰型態。遊戲會在關卡入口、首領登場和終戰變身時自動記錄，下次從首頁選「接關」就能繼續。

![吞票獸貼到眼前，第一句「失物箱裡壓著票」開始倒數](media/ticket-maw-v060.png)

**想專練長文？** 選「直接挑戰 BOSS」，從 12 位對手中挑一位。每位都有六篇專屬故事，共 72 篇。每篇四句，打完一句扣首領一格血。六篇都出過才重新洗牌，重開遊戲也會記住篇目。擊敗首領後，牠會滿血回來，你則帶著剩餘體力和分數繼續下一輪。

**想慢慢看美術？** 到「設定集」點圖或按空白鍵放大，用 `←` `→` 翻頁、`PgUp` `PgDn` 換場景，按 `Esc` 縮回。

## 用原始碼啟動

1. 在 [Releases](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases) 下載並解壓縮 `Source code`，或用 Git 複製這個專案。只想玩遊戲請選檔名有 `win64` 的 ZIP。
2. 開啟 **Godot 4.7.1 Standard**，在專案管理員選「匯入」，選取根目錄的 `project.godot`。
3. 等待素材匯入完成，按 **F5**，切到英文輸入。

從編輯器執行 Debug 版時，可在屍潮選關、暫停或敗北畫面按 `F2` 看本機戰報。提供下載的 Windows Release 版不記錄這份戰報，仍會保留接關進度、首領篇目與屍潮手速。

## 開發驗證

Windows 可執行 `VerifyRelease.cmd` 匯入素材並跑 15 套測試，涵蓋全關卡、接關、首領長文、許氏鍵位、異讀、屍潮調速、增援與戰報。預設使用 PATH 中的 `godot`。第一個參數可指定 Godot 編輯器執行檔，第二個參數可指定匯出的遊戲 EXE，以驗證內嵌資源。

其他平台可在專案根目錄執行單項測試，例如全關卡流程。

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/campaign_flow.gd
```

要自行匯出 Windows 版，請先安裝與編輯器版本相符的官方匯出範本，建立 `build` 資料夾，再執行以下指令。

```sh
godot --headless --path . --export-release "Windows Desktop" build/HsuHouseOfTheDead.exe
```

## 授權

### 程式碼

《許氏鬼屋》的自寫遊戲程式、許氏鍵位輸入與讀音判定、測試、著色器和工具腳本採用 MIT。使用、修改或散布時請保留著作權與授權聲明。[MIT 授權全文](LICENSE)

### 美術與詞庫資料

遊戲內的 82 張美術圖像由 NikoLu313 規劃、選稿，使用 AI 工具生成。遊戲美術與自編詞庫資料（首領長文、詞條、注音與異讀對照）均採 CC BY-NC 4.0。共用異讀與詞內標音資料見 [reading_rules.gd](scripts/reading_rules.gd) 的 `COMMON` 和 `IN_WORD`，讀音判定程式仍採 MIT。

歡迎非商業分享、改作。請標示「《許氏鬼屋》／NikoLu313」，附上授權連結，並註明是否修改。商業使用請另行取得同意。[素材與詞庫範圍](licenses/Content.txt) · [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/deed.zh-hant)

### 引擎與第三方元件

遊戲使用 Godot Engine 4.7.1。匯出的 Windows 版內含引擎與第三方元件的著作權及授權聲明。[Godot 與第三方聲明](licenses/Godot-Licenses.txt) · [Godot 授權說明](https://godotengine.org/license/)
