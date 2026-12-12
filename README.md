# 許氏鬼屋 · Hsu’s House of the Dead

**末班車到了。手別離開鍵盤。**

《許氏鬼屋》是用**許氏注音鍵位**迎戰怪物的繁體中文打字遊戲。怪會從兩側逼近：先按詞牌上的首鍵鎖定，打完一個字把牠擊退，打完整個詞就能擊倒牠。首領貼到眼前時，換你在倒數結束前打完一句故事。

[**下載 Windows x64 版（ZIP）**](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/download/v0.5.2/HsuHouseOfTheDead-v0.5.2-win64.zip) · [版本說明與 SHA-256](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/tag/v0.5.2)

![第一大關實機短預覽：在雨夜月臺打字迎敵，接著挑戰首領](media/station-preview.gif)

[**看 9 秒實機預告（MP4，有聲）**](media/station-trailer.mp4) · 取自早期試玩版，v0.5.2 的首領戰已改為長文。

## 三個地方，九關打到底

從**末班車站**的雨夜月臺出發，經過**古堡血月**，再進入**深海沉城**。每個大關都有自己的開門登場。清完一路上的怪與首領，最後在無字印刷所迎戰三階段終戰。

![三大關實機過場：列車開門接候車月臺、馬車開門接城門獵場、潛艇開艙接霧港碼頭](media/act-entrances.jpg)

- **闖關模式**：九個小關，各有一名關底首領。遊戲會在關卡入口、首領登場及終戰變身時自動記錄，下次可從首頁選「接關」。
- **屍潮模式**：怪從兩翼接連逼近，每張牌只打一個字。適合練還不熟的許氏鍵位，也可以挑戰自己能撐多久。
- **直接挑戰 BOSS**　用方向鍵和 Enter 或滑鼠選擇九位關底首領或終戰三個型態。每次擊破後，同一位首領會滿血回來。得分和剩餘體力會延續，三格體力用盡時結算。

## 72 篇首領故事

闖關和直接挑戰都能讀到每位首領專屬的六篇故事。每篇四句，打完一句扣首領一格血。六篇都出過才重新洗牌，重開遊戲也會記住進度。四臂排字偶把句子拆成兩張牌，按首鍵決定先打哪張。終印機甲的每篇故事都以「回程」收尾。

![首領實機截圖：吞票獸近身，詞牌亮起後開始倒數](media/ticket-maw.jpg)

*早期試玩版的吞票獸。新版出場一樣貼臉，第一句亮起後開始倒數。*

## 第一次玩

1. 切到**英文輸入**。遊戲判讀實體按鍵，不用另外安裝許氏輸入法。
2. 看詞牌第一個英文字母，按下去鎖定目標。這一鍵也算進第一個字。
3. 接著照畫面下方的鍵帽打完。每個字用聲調鍵收尾：一聲按空白，二／三／四聲按 `D`／`F`／`J`，輕聲按 `S`。忘記鍵位可在首頁看「操作說明」。

例如「車票」：**車** `V → G → 空白`；**票** `P → E → W → J`。按 `Backspace` 退一鍵，`Esc` 暫停。

## Windows 直接玩

下載上方的 `HsuHouseOfTheDead-v0.5.2-win64.zip`，先解壓縮整個檔案，再雙擊 `HsuHouseOfTheDead.exe`。遊戲已內含素材與執行環境，無須安裝 Godot。

在 Releases 頁面請選有 `win64` 的 ZIP。標示為 `Source code` 的檔案供開發者使用。

## 用原始碼啟動

1. 下載並解壓縮專案，或用 Git 複製這個 repository。
2. 開啟 **Godot 4.7.1 Standard**，在專案管理員選「匯入」，選取根目錄的 `project.godot`。
3. 等待素材匯入完成，按 **F5**。切到**英文輸入**，在首頁選「開始遊戲」。初次接觸許氏鍵位，可以先開「操作說明」看鍵盤對照。

## 開發驗證

Windows 可執行 `VerifyRelease.cmd`，依序匯入素材並跑十套驗證，包含九關、接關、終戰、屍潮、詞庫與許氏鍵位。程式預設使用 PATH 中的 `godot`。也可把 Godot 編輯器的執行檔路徑當作第一個參數，第二個參數可選填匯出的遊戲 EXE，以驗證該成品內嵌的資源。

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

遊戲內的 82 張美術圖像由 NikoLu313 規劃、選稿，使用 AI 工具生成。遊戲美術與自編詞庫資料（首領長文、詞條、注音與異讀對照）均採 CC BY-NC 4.0。歡迎非商業分享、改作。請標示「《許氏鬼屋》／NikoLu313」，附上授權連結，並註明是否修改。商業使用請另行取得同意。[素材與詞庫範圍](licenses/Content.txt) · [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/deed.zh-hant)

### 引擎與第三方元件

遊戲使用 Godot Engine 4.7.1。匯出的 Windows 版內含引擎與第三方元件的著作權及授權聲明。[Godot 與第三方聲明](licenses/Godot-Licenses.txt) · [Godot 授權說明](https://godotengine.org/license/)
