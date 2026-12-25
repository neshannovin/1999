using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;

static class Program {
    [STAThread]
    static void Main(){
        ApplicationConfiguration.Initialize();
        using var mutex=new Mutex(true,@"Local\AvaPersianVoice",out bool first);
        if(first) Application.Run(new Ava());
        else Environment.ExitCode=113;
    }
}

sealed class Bubble : Form {
    protected override bool ShowWithoutActivation => true;
    protected override CreateParams CreateParams {
        get {var p=base.CreateParams;p.ExStyle|=0x08000080;return p;}
    }
    public readonly Label Caption=new(){Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleCenter};
    public Bubble(){
        FormBorderStyle=FormBorderStyle.None;
        ShowInTaskbar=false;TopMost=true;
        StartPosition=FormStartPosition.Manual;
        Size=new Size(300,60);
        BackColor=Color.FromArgb(9,76,71);ForeColor=Color.White;
        Font=new Font("Segoe UI",11);
        Controls.Add(Caption);
    }
}

sealed class Ava : Form {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h,int id,uint mods,uint key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h,int id);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
    [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint thread,ref GuiInfo info);
    [StructLayout(LayoutKind.Sequential)] struct GuiInfo {
        public int size,flags;
        public IntPtr active,focus,capture,menu,move,caret;
        public int left,top,right,bottom;
    }
    [StructLayout(LayoutKind.Explicit,Size=40)] struct Input {
        [FieldOffset(0)] public uint type;
        [FieldOffset(10)] public ushort scan;
        [FieldOffset(12)] public uint flags;
    }
    [DllImport("user32.dll")] static extern uint SendInput(uint count,Input[] inputs,int size);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    static IntPtr Focused(IntPtr window){
        var info=new GuiInfo{size=Marshal.SizeOf<GuiInfo>()};
        return GetGUIThreadInfo(GetWindowThreadProcessId(window,out _),ref info)?info.focus:IntPtr.Zero;
    }
    static readonly string folder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"AvaVoice");
    readonly string config=Path.Combine(folder,"shortcut");
    readonly WebView2 view=new(){Dock=DockStyle.Fill};
    readonly Bubble bubble=new();
    readonly (uint mods,uint key)[] keys={(6,32),(3,32),(6,120),(1,120)};
    int keyIndex=-1;
    bool ready,recording,finishing;
    IntPtr target,focus;
    public Ava(){
        Icon=System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Text="آوا";ClientSize=new Size(560,760);MinimumSize=new Size(360,480);
        StartPosition=FormStartPosition.CenterScreen;
        Controls.Add(view);
        Shown+=Init;
        FormClosed+=(_,_)=>{UnregisterHotKey(Handle,1);bubble.Dispose();};
    }
    async void Init(object sender,EventArgs e){
        try {
            Directory.CreateDirectory(folder);
            var options=new CoreWebView2EnvironmentOptions("--autoplay-policy=no-user-gesture-required");
            var env=await CoreWebView2Environment.CreateAsync(null,Path.Combine(folder,"profile"),options);
            await view.EnsureCoreWebView2Async(env);
            var core=view.CoreWebView2;
            core.SetVirtualHostNameToFolderMapping("ava.example",Path.Combine(AppContext.BaseDirectory,"web"),CoreWebView2HostResourceAccessKind.DenyCors);
            core.Settings.AreDevToolsEnabled=false;
            core.Settings.AreDefaultContextMenusEnabled=false;
            core.Settings.IsStatusBarEnabled=false;
            core.NavigationStarting+=(_,a)=>a.Cancel=a.Uri!="https://ava.example/index.html";
            core.NewWindowRequested+=(_,a)=>a.Handled=true;
            core.PermissionRequested+=(_,a)=>a.State=a.Uri.StartsWith("https://ava.example/")&&
                a.PermissionKind==CoreWebView2PermissionKind.Microphone?CoreWebView2PermissionState.Allow:CoreWebView2PermissionState.Deny;
            core.WebMessageReceived+=MessageFromPage;
            core.Navigate("https://ava.example/index.html");
        }catch(Exception ex){MessageBox.Show("WebView2 Runtime را نصب یا به‌روز کنید\n"+ex.Message);Close();}
    }
    void Js(string script)=>_ = view.ExecuteScriptAsync(script);
    void Notice(string text)=>Js("notice("+JsonSerializer.Serialize(text)+")");
    void SetKey(int i){
        if(i<0||i>=keys.Length)return;
        UnregisterHotKey(Handle,1);
        bool Bind(int n)=>RegisterHotKey(Handle,1,keys[n].mods|0x4000,keys[n].key);
        if(Bind(i)){
            keyIndex=i;
            File.WriteAllText(config,i.ToString());
        }else{
            if(keyIndex>=0&&!Bind(keyIndex))keyIndex=-1;
            Notice("میانبر در دسترس نیست، میانبر دیگری انتخاب کنید");
        }
        Js($"keyIndex({keyIndex})");
    }
    async void MessageFromPage(object sender,CoreWebView2WebMessageReceivedEventArgs a){
        if(a.Source!="https://ava.example/index.html")return;
        var parts=a.TryGetWebMessageAsString().Split('|',2);
        if(parts.Length!=2)return;
        var text=parts[1];
        try{
            switch(parts[0]){
                case "verify" when Environment.GetEnvironmentVariable("AVA_VERIFY")=="1":
                    File.WriteAllText(Path.Combine(folder,"verification.txt"),text);
                    Environment.Exit(text.StartsWith("PASS ")?0:1);
                    break;
                case "ready":
                    ready=true;
                    if(Environment.GetCommandLineArgs().Contains("--lesson")){
                        using var reader=new StreamReader(Console.OpenStandardInput(),Encoding.UTF8);
                        var request=await reader.ReadLineAsync();
                        if(request!=null)Js("openLesson(JSON.parse("+JsonSerializer.Serialize(request)+"))");
                        break;
                    }
                    SetKey(File.Exists(config)&&int.TryParse(File.ReadAllText(config),out int i)?i:0);
                    break;
                case "pair" when Environment.GetCommandLineArgs().Contains("--lesson"):
                    using(var output=Console.OpenStandardOutput()){
                        var bytes=Encoding.UTF8.GetBytes(text);
                        output.Write(bytes,0,bytes.Length);
                    }
                    Close();break;
                case "key": SetKey(int.Parse(text));break;
                case "copy": if(text.Length>0){Clipboard.SetText(text);Notice("کپی شد");}break;
                case "save":
                    using(var dlg=new SaveFileDialog{Filter="متن|*.txt",FileName="آوا.txt"}){
                        if(dlg.ShowDialog(this)==DialogResult.OK)File.WriteAllText(dlg.FileName,text,Encoding.UTF8);
                    }
                    break;
                case "listening":bubble.Caption.Text="● در حال ضبط  ·  برای پایان دوباره میانبر را بزنید";break;
                case "error":
                    ResetBubble();Show();WindowState=FormWindowState.Normal;Activate();Notice(text);break;
                case "insert":
                    if(!recording)break;
                    finishing=true;
                    for(int j=0;j<60&&new[]{16,17,18,32,120}.Any(k=>GetAsyncKeyState(k)<0);j++)await Task.Delay(25);
                    bool ok=true;
                    for(int pos=0;pos<text.Length;pos+=128){
                        if(target!=GetForegroundWindow()||focus==IntPtr.Zero||focus!=Focused(target)||
                           new[]{16,17,18}.Any(k=>GetAsyncKeyState(k)<0)){ok=false;break;}
                        var input=text.Skip(pos).Take(128).SelectMany(c=>new[]{
                            new Input{type=1,scan=c,flags=4},new Input{type=1,scan=c,flags=6}}).ToArray();
                        if(SendInput((uint)input.Length,input,40)!=input.Length){ok=false;break;}
                    }
                    ResetBubble();
                    Js(ok?"completeInsert(true)":"completeInsert(false)");
                    if(!ok){WindowState=FormWindowState.Normal;Activate();Notice("درج کامل نشد، متن را از اینجا کپی کنید");}
                    break;
            }
        }catch(Exception ex){ResetBubble();Notice(ex.Message);}
    }
    void ResetBubble(){recording=finishing=false;bubble.Hide();}
    protected override void WndProc(ref Message m){
        if(m.Msg==0x312&&ready&&!finishing){
            if(recording){finishing=true;bubble.Caption.Text="در حال پایان ضبط…";Js("halt()");}
            else{
                target=GetForegroundWindow();focus=Focused(target);
                if(target==Handle){Js("tile()");return;}
                recording=true;
                var rect=Screen.FromHandle(target).WorkingArea;
                bubble.Location=new Point(rect.Left+(rect.Width-bubble.Width)/2,rect.Bottom-bubble.Height-32);
                bubble.Caption.Text="آماده‌سازی میکروفون…";bubble.Show();
                Js("quick()");
            }
        }
        base.WndProc(ref m);
    }
}
