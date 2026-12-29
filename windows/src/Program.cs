using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shell;
using System.Windows.Threading;
using Forms=System.Windows.Forms;

namespace MeteoWindows;
internal static class Program
{
    [STAThread] public static int Main(string[] args)
    {
        bool smoke=args.Length>0&&args[0]=="--smoke";
        using var mutex=new Mutex(true,smoke?"Local\\MeteoWindows.Smoke":"Local\\MeteoWindows",out bool unique);
        if(!unique){if(!smoke)MessageBox.Show("Mirivue Météo est déjà ouverte. Retrouve-la dans la zone de notification.","Mirivue Météo");return 0;}
        var culture=CultureInfo.GetCultureInfo("fr-FR");
        CultureInfo.DefaultThreadCurrentCulture=culture;CultureInfo.DefaultThreadCurrentUICulture=culture;
        var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};
        var folder=smoke?Path.Combine(Path.GetTempPath(),"MeteoWindows-smoke-"+Guid.NewGuid().ToString("N")):PackageSupport.Folder();
        using var controller=new Controller(app,folder,smoke);
        app.Startup+=async (_,_)=>{
            try {
                controller.Start();
                if(smoke) {
                    var path=args.Length>1?args[1]:Path.Combine(folder,"smoke.png");
                    await controller.Smoke(path);
                    if(PackageSupport.HasIdentity)File.AppendAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path))!,"meteo-glass-test.txt"),"; MSIX identity: "+Windows.ApplicationModel.Package.Current.Id.Name);
                    app.Shutdown(0);
                }
            } catch(Exception e) {
                if(smoke) {if(args.Length>2)File.WriteAllText(args[2],e.ToString());app.Shutdown(1);}
                else {MessageBox.Show(e.Message,"Mirivue Météo",MessageBoxButton.OK,MessageBoxImage.Error);app.Shutdown(1);}
            }
        };
        return app.Run();
    }
}
internal sealed class Controller:IDisposable
{
    readonly Application app;readonly string folder;readonly bool demo; readonly WeatherClient client;
    readonly DispatcherTimer timer=new(){Interval=TimeSpan.FromMinutes(1)};
    readonly CancellationTokenSource lifetime=new();Forms.NotifyIcon? tray; Card? card; bool quitting,busy;
    WeatherResult? result; bool hourly; DateTimeOffset nextRefresh=DateTimeOffset.MinValue;
    public Preferences P {get;private set;}
    public Controller(Application app,string folder,bool demo) {
        this.app=app;this.folder=folder;this.demo=demo;P=demo?new Preferences():Preferences.Load(folder);client=new WeatherClient(folder);
        timer.Tick+=async (_,_)=>{card?.Render(result,busy,hourly);if(DateTimeOffset.UtcNow>=nextRefresh)await Refresh();};
    }
    public void Start() {
        CreateCard();
        if(demo)return;
        var icon=System.Drawing.Icon.ExtractAssociatedIcon(Environment.ProcessPath!);
        tray=new Forms.NotifyIcon{Text="Mirivue Météo",Icon=icon??System.Drawing.SystemIcons.Application,Visible=true};
        var menu=new Forms.ContextMenuStrip();
        menu.Items.Add("Afficher",null,(_,_)=>app.Dispatcher.Invoke(Show));
        menu.Items.Add("Configurer…",null,(_,_)=>app.Dispatcher.Invoke(Configure));
        menu.Items.Add("Aide…",null,(_,_)=>app.Dispatcher.Invoke(Help));
        menu.Items.Add("Quitter",null,(_,_)=>app.Dispatcher.Invoke(Quit));
        tray.ContextMenuStrip=menu;tray.DoubleClick+=(_,_)=>app.Dispatcher.Invoke(Show);
        timer.Start();_=Refresh();
    }
    void RememberLocation() {
        if(card==null)return;P.Left=card.Left;P.Top=card.Top;
    }
    void CreateCard() {
        var old=card;var left=P.Left;var top=P.Top;
        var next=new Card(P,Show,Configure,Help,Quit,()=>_=Refresh(),value=>{hourly=value;card?.Render(result,busy,hourly);},demo);
        card=next;app.MainWindow=next;
        next.Render(result,busy,hourly);
        next.Closing+=(_,e)=>{if(!quitting&&ReferenceEquals(card,next)){e.Cancel=true;RememberLocation();next.Hide();TrySave();}};
        next.LocationChanged+=(_,_)=>{if(ReferenceEquals(card,next)&&next.IsVisible)RememberLocation();};
        next.Show();next.Place(left,top);next.SendToDesktop();
        if(old!=null)old.Close();
    }
    void Show() {if(card==null)return;card.Show();card.WindowState=WindowState.Normal;card.Activate();}
    void TrySave(){if(!demo)try{P.Save(folder);}catch(IOException){}catch(UnauthorizedAccessException){}}
    void Configure() {
        if(card==null||busy)return;
        Show();RememberLocation();var w=new SettingsWindow(P){Owner=card};card.IsSettingsOpen=true;bool? accepted;try{accepted=w.ShowDialog();}finally{card.IsSettingsOpen=false;}if(accepted!=true){card.SendToDesktop();return;}
        bool locationChanged=P.Key!=w.Result!.Key;P=w.Result!;
        if(locationChanged)result=null;TrySave();CreateCard();if(locationChanged)_=Refresh();
    }
    void Help() {
        if(card==null||card.IsSettingsOpen)return;
        Show();card.IsSettingsOpen=true;
        try{new HelpWindow(PackageSupport.HasIdentity){Owner=card}.ShowDialog();}
        finally{card.IsSettingsOpen=false;card.SendToDesktop();}
    }
    async Task Refresh() {
        if(busy||quitting)return;
        if(demo){var now=DateTimeOffset.Now;result=new(WeatherData.Parse(WeatherData.Fixture(now),now,TimeZoneInfo.Local),now,"");card?.Render(result,false,hourly);return;}
        busy=true;card?.Render(result,true,hourly);
        nextRefresh=DateTimeOffset.UtcNow.AddMinutes(5);
        try{result=await client.Refresh(P,lifetime.Token);}
        catch(OperationCanceledException){}catch(Exception){result=new(result?.Forecast,result?.Updated??DateTimeOffset.MinValue,"Météo indisponible");}
        finally{busy=false;if(!quitting)card?.Render(result,false,hourly);}
    }
    public async Task Smoke(string path) {
        await Refresh();if(result?.Forecast?.Daily.Count!=6||result.Forecast.Hourly.Count!=6)throw new InvalidOperationException("Modèle incomplet");
        card!.UpdateLayout();await Dispatcher.Yield(DispatcherPriority.ApplicationIdle);
        string glassReport=FrostedWallpaper.Validate();
        DesktopWindowStyle.Validate(card);
        glassReport += "; outil Alt+Tab et ordre arrière-plan OK"; File.WriteAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path))!, "meteo-glass-test.txt"), glassReport+" ; API papier peint runner : "+(new WallpaperReader().Read()!=null?"image disponible":"aucune image disponible")); card.RefreshWallpaper();
        await Dispatcher.Yield(DispatcherPriority.ApplicationIdle);
        await Task.Delay(250);card.UpdateLayout();
        if (!card.GlassReady) throw new InvalidOperationException("Vrai fond flouté non chargé");
        if(card.LayoutRows<10||card.ActualWidth<400||card.ActualHeight<300)throw new InvalidOperationException("Taille du panneau incorrecte");
        string expectedSun=WeatherData.DaylightWithTimes(DateTime.Now,P.Latitude,P.Longitude,TimeZoneInfo.Local);
        if(card.SolarLabel!=expectedSun||!expectedSun.Contains("(de ")||!card.SolarFits)throw new InvalidOperationException("Horaires solaires absents ou rognés");
        double originalWidth=card.Width;card.Width=400;await Dispatcher.Yield(DispatcherPriority.ApplicationIdle);card.UpdateLayout();
        if(Math.Abs(card.ActualWidth-400)>1||card.SolarLabel!=expectedSun||!card.SolarFits)throw new InvalidOperationException("Horaires solaires rognés en largeur minimale");
        card.Width=originalWidth;await Dispatcher.Yield(DispatcherPriority.ApplicationIdle);card.UpdateLayout();card.RefreshWallpaper();
        File.AppendAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path))!, "meteo-glass-test.txt"),"; horaires solaires OK (400 et "+originalWidth+" DIP) : "+expectedSun);
        var png=new PngBitmapEncoder();var bitmap=new RenderTargetBitmap((int)Math.Ceiling(card.ActualWidth),(int)Math.Ceiling(card.ActualHeight),96,96,PixelFormats.Pbgra32);
        bitmap.Render(card);
        // Verify the visible card, not only the standalone sampler. In the
        // synthetic blue wallpaper the bottom margin must be blue-tinted, not
        // the gray fallback. Measure several empty border-adjacent points.
        var pixels=new byte[bitmap.PixelWidth*bitmap.PixelHeight*4];bitmap.CopyPixels(pixels,bitmap.PixelWidth*4,0);
        int blue=0;for(int y=bitmap.PixelHeight-12;y<bitmap.PixelHeight-5;y++)for(int x=20;x<bitmap.PixelWidth-20;x++){int i=(y*bitmap.PixelWidth+x)*4;if(pixels[i]>pixels[i+2]+15)blue++;}
        if(blue<100)throw new InvalidOperationException("Le fond flouté n’apparaît pas dans la fenêtre WPF : "+blue);
        File.AppendAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path))!, "meteo-glass-test.txt"),"; fenêtre visible, pixels bleus="+blue);
        png.Frames.Add(BitmapFrame.Create(bitmap));Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(path))!);using(var stream=File.Create(path))png.Save(stream);
        hourly=true; card.Render(result,false,hourly);card.UpdateLayout();if(card.ForecastCount!=6)throw new InvalidOperationException("Vue horaire");
        int originalRows=card.LayoutRows; P.ShowDetails=false;P.ShowDaylight=false;P.ShowDecimals=true;card.Render(result,false,false);if(card.SolarLabel!=null||card.LayoutRows>originalRows-4)throw new InvalidOperationException("Configuration non appliquée");
        var settings=new SettingsWindow(P); if(!settings.BlurLabel.Text.Contains("65 %")) throw new InvalidOperationException("Pourcentage initial absent"); settings.BlurSlider.Value=35; if(!settings.BlurLabel.Text.Contains("35 %")) throw new InvalidOperationException("Pourcentage non actualisé"); settings.BlurSlider.Value=100; if(!settings.BlurLabel.Text.Contains("100 %")) throw new InvalidOperationException("Pourcentage maximum absent"); settings.Close();
        if(!card.ContextMenu.Items.OfType<MenuItem>().Any(item=>Equals(item.Header,"Aide…"))||!Equals(settings.HelpButton.Content,"Aide…"))throw new InvalidOperationException("Entrée Aide absente");
        var help=new HelpWindow(true){Owner=card};bool helpShown=false;
        help.Loaded+=(_,_)=>{helpShown=help.Body.Text.Contains("Applications → Démarrage")&&help.Body.Text.Contains("Mirivue Météo");help.Dispatcher.BeginInvoke(new Action(help.Close));};
        help.ShowDialog();if(!helpShown)throw new InvalidOperationException("Aide Store non affichée");
        var portableHelp=new HelpWindow(false);if(!portableHelp.Body.Text.Contains("shell:startup"))throw new InvalidOperationException("Aide portable absente");portableHelp.Close();
        File.AppendAllText(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(path))!, "meteo-glass-test.txt"),"; aide démarrage Store et portable OK");
        card.ForceFallbackForTest();if(card.GlassReady)throw new InvalidOperationException("Repli fond incorrect");
        P.Background=1;CreateCard();await Dispatcher.Yield(DispatcherPriority.ApplicationIdle); DesktopWindowStyle.AssertToolWindow(card!);
        if(!card!.AllowsTransparency)throw new InvalidOperationException("Fond transparent");
        P.Background=0;CreateCard();DesktopWindowStyle.AssertToolWindow(card!);if(card!.AllowsTransparency)throw new InvalidOperationException("Fond standard");
        quitting=true;card.Close();
    }
    void Quit(){quitting=true;RememberLocation();TrySave();app.Shutdown();}
    public void Dispose(){timer.Stop();lifetime.Cancel();if(tray!=null){tray.Visible=false;tray.Dispose();}client.Dispose();lifetime.Dispose();}
}
internal sealed class Card:Window
{
    readonly Preferences p;readonly Action configure,refresh;readonly Action<bool> toggle;
    readonly Border surface;readonly StackPanel content;readonly bool requestedGlass,demo;
    readonly WallpaperReader wallpaperReader=new();
    readonly DispatcherTimer relocation=new(){Interval=TimeSpan.FromMilliseconds(140)};
    readonly DispatcherTimer wallpaperPoll=new(){Interval=TimeSpan.FromSeconds(15)};
    WallScene? wallpaper;DateTime lastRead=DateTime.MinValue;
    public bool GlassReady {get;private set;}
    public bool IsSettingsOpen {get;set;}
    bool highContrast=>SystemParameters.HighContrast;
    public int LayoutRows {get;private set;} public int ForecastCount {get;private set;}
    TextBlock? solarTitle,solarValue;
    public string? SolarLabel=>solarValue?.Text;
    public bool SolarFits=>solarTitle!=null&&solarValue!=null&&
        solarTitle.ActualWidth>0&&solarValue.ActualWidth>0&&
        solarTitle.DesiredSize.Width<=solarTitle.ActualWidth+solarTitle.Margin.Left+solarTitle.Margin.Right+1&&solarValue.DesiredSize.Height<=solarValue.ActualHeight+1&&
        solarValue.ActualHeight>0;
    static SolidColorBrush Brush(string color)=>(SolidColorBrush)new BrushConverter().ConvertFromString(color)!;
    Brush Fg=>highContrast?SystemColors.WindowTextBrush:Brush("#FFF5F5F5");
    Brush Muted=>highContrast?SystemColors.GrayTextBrush:Brush("#FFCCCCD4");
    Brush Accent=>highContrast?SystemColors.HighlightBrush:Brush("#FF35A4D3");
    public Card(Preferences prefs,Action show,Action configure,Action help,Action quit,Action refresh,Action<bool> toggle,bool demo=false) {
        this.demo=demo;p=prefs;this.configure=configure;this.refresh=refresh;this.toggle=toggle;requestedGlass=p.Background==2;
        Title="Mirivue Météo";WindowStyle=WindowStyle.None;ResizeMode=ResizeMode.NoResize;ShowInTaskbar=false;ShowActivated=false;
        AllowsTransparency=p.Background!=0 && !highContrast;
        Background=Brushes.Transparent;SizeToContent=SizeToContent.Height;Width=p.Width;MinWidth=400;MaxWidth=850;Topmost=p.Topmost;
        FontFamily=new FontFamily("Segoe UI");FontSize=17;
        surface=new Border{BorderThickness=new Thickness(1),CornerRadius=new CornerRadius(10),Padding=new Thickness(10,12,10,14),SnapsToDevicePixels=true};
        content=new StackPanel{Orientation=Orientation.Vertical};
        surface.Child=content; Content=surface;
        ContextMenu=new ContextMenu();
        AddMenu("Configurer…",configure);AddMenu("Actualiser",refresh);AddMenu("Aide…",help);AddMenu("Quitter",quit);
        if(requestedGlass){
            ContextMenu.Items.Add(new Separator());
            var glassStatus=new MenuItem{IsEnabled=false};
            ContextMenu.Items.Add(glassStatus);
            ContextMenu.Opened+=(_,_)=>glassStatus.Header=GlassReady?"Verre dépoli : papier peint chargé":"Verre dépoli : fond standard de secours";
        }
        SourceInitialized+=(_,_)=>{ApplyCorner(); DesktopWindowStyle.Apply(new WindowInteropHelper(this).Handle);};
        Loaded+=(_,_)=>DesktopWindowStyle.Apply(new WindowInteropHelper(this).Handle);
        Deactivated+=(_,_)=>Dispatcher.BeginInvoke(new Action(()=>{if(!IsActive&&!IsSettingsOpen&&ContextMenu?.IsOpen!=true)SendToDesktop();}), DispatcherPriority.Background);
        ContextMenu.Closed+=(_,_)=>{if(!IsActive&&!IsSettingsOpen)SendToDesktop();};
        if(requestedGlass){
            relocation.Tick+=(_,_)=>{relocation.Stop();RefreshWallpaper();};
            wallpaperPoll.Tick+=(_,_)=>{lastRead=DateTime.MinValue;ScheduleWallpaper();};
            LocationChanged+=(_,_)=>ScheduleWallpaper();
            SizeChanged+=(_,_)=>ScheduleWallpaper();
            Loaded+=(_,_)=>ScheduleWallpaper();
            IsVisibleChanged+=(_,_)=>{if(IsVisible){wallpaperPoll.Start();ScheduleWallpaper();}else{relocation.Stop();wallpaperPoll.Stop();}};
            Closed+=(_,_)=>{relocation.Stop();wallpaperPoll.Stop();};
        }
        surface.MouseLeftButtonDown+=(_,e)=>{if(e.ButtonState==MouseButtonState.Pressed){try{DragMove();}catch(InvalidOperationException){}}};
        ApplyColor();
    }
    void AddMenu(string title,Action a){var item=new MenuItem{Header=title};item.Click+=(_,_)=>a();ContextMenu.Items.Add(item);}
    public void Place(double? left,double? top) {
        var screens=Forms.Screen.AllScreens;var dpi=VisualTreeHelper.GetDpi(this);
        bool inArea=left.HasValue&&top.HasValue&&double.IsFinite(left.Value)&&double.IsFinite(top.Value)&&screens.Any(s=>{
            var b=s.WorkingArea;return left.Value*dpi.DpiScaleX>=b.Left-20&&left.Value*dpi.DpiScaleX+Math.Min(120,Width*dpi.DpiScaleX)<b.Right&&top.Value*dpi.DpiScaleY>=b.Top-20&&top.Value*dpi.DpiScaleY+50<b.Bottom;});
        if(inArea){Left=left!.Value;Top=top!.Value;}else{var area=SystemParameters.WorkArea;Left=Math.Max(area.Left+12,area.Right-Width-18);Top=area.Top+18;}
    }
    public void SendToDesktop(){if(!p.Topmost&&IsVisible&&!IsSettingsOpen&&ContextMenu?.IsOpen!=true)DesktopWindowStyle.SendToBack(new WindowInteropHelper(this).Handle);}
    void ApplyCorner(){
        if(AllowsTransparency)return;
        if(OperatingSystem.IsWindowsVersionAtLeast(10,0,22000)){
            int corner=2;DwmSetWindowAttribute(new WindowInteropHelper(this).Handle,33,ref corner,4);
        }
    }
    void ScheduleWallpaper(){if(requestedGlass&&IsVisible){relocation.Stop();relocation.Start();}}
    public void RefreshWallpaper(){
        if(!requestedGlass||!IsVisible||highContrast){ApplyColor();return;}
        try{
            if(surface.ActualWidth<1||surface.ActualHeight<1)return;
            var at=surface.PointToScreen(new Point(0,0));var dpi=VisualTreeHelper.GetDpi(surface);
            var region=new Rect(at.X,at.Y,surface.ActualWidth*dpi.DpiScaleX,surface.ActualHeight*dpi.DpiScaleY);
            if(demo)wallpaper=FrostedWallpaper.Fixture(new Rect(region.X-300,region.Y-300,region.Width+600,region.Height+600),false);
            else if(DateTime.UtcNow-lastRead>TimeSpan.FromSeconds(10)){
                wallpaper=wallpaperReader.Read();lastRead=DateTime.UtcNow;
            }
            var image=FrostedWallpaper.Sample(wallpaper,region,p.Intensity,dpi.DpiScaleX);
            if(image==null){ApplyColor();return;}
            surface.Background=new ImageBrush(image){Stretch=Stretch.Fill};
            surface.BorderBrush=Brush("#55A5A6B1");GlassReady=true;
        }catch(Exception e) when(e is InvalidOperationException or ArgumentException or IOException or COMException){ApplyColor();}
    }
    public void ForceFallbackForTest(){if(demo)ApplyColor();}
    void ApplyColor(){
        GlassReady=false;
        if(highContrast){surface.Background=SystemColors.WindowBrush;surface.BorderBrush=SystemColors.WindowTextBrush;return;}
        if(p.Background==1){surface.Background=Brushes.Transparent;surface.BorderBrush=Brushes.Transparent;return;}
        surface.BorderBrush=Brush("#55A5A6B1");
        surface.Background=Brush("#F02A2937");
    }
    [DllImport("dwmapi.dll")]static extern int DwmSetWindowAttribute(IntPtr hwnd,int attr,ref int value,int size);
    TextBlock T(string s,double size=17,bool muted=false,bool bold=false) => new(){Text=s,FontSize=size,Foreground=muted?Muted:Fg,FontWeight=bold?FontWeights.SemiBold:FontWeights.Normal,VerticalAlignment=VerticalAlignment.Center,TextTrimming=TextTrimming.CharacterEllipsis};
    static Grid Grid2(params GridLength[] widths){var g=new Grid();foreach(var w in widths)g.ColumnDefinitions.Add(new ColumnDefinition{Width=w});return g;}
    static void Add(Grid g,UIElement item,int col){Grid.SetColumn(item,col);g.Children.Add(item);}
    static readonly GridLength Star=new(1,GridUnitType.Star),Auto=GridLength.Auto;
    static readonly Dictionary<string,BitmapImage> Images=new();
    static Image WeatherIcon(string code,int size){
        var img=new Image{Width=size,Height=size,Stretch=Stretch.Uniform,VerticalAlignment=VerticalAlignment.Center};
        if(!System.Text.RegularExpressions.Regex.IsMatch(code??"","^[a-z_]{1,48}$"))return img;
        try {
            if(!Images.TryGetValue(code!,out var b)){b=new BitmapImage(new Uri("pack://application:,,,/Assets/"+code+".png"));b.Freeze();Images[code!]=b;}
            img.Source=b;
        }catch(IOException){}catch(NotSupportedException){}
        return img;
    }
    Button Button(string label,Action action,bool selected=false,bool refreshButton=false){
        var b=new Button{Content=label,FontFamily=refreshButton?new FontFamily("Segoe MDL2 Assets"):FontFamily,FontSize=refreshButton?19:17,Height=refreshButton?32:38,MinWidth=refreshButton?32:0,Foreground=Fg,
            Padding=new Thickness(4),Background=highContrast?SystemColors.ControlBrush:selected?Brush("#FF2B5970"):refreshButton?Brushes.Transparent:Brush("#FF2B2D31"),
            BorderBrush=selected?Accent:refreshButton?Brushes.Transparent:Brush("#FF55565E"),BorderThickness=new Thickness(1),Cursor=Cursors.Hand};
        var border=new FrameworkElementFactory(typeof(Border));border.SetValue(Border.CornerRadiusProperty,new CornerRadius(5));border.SetBinding(Border.BackgroundProperty,new System.Windows.Data.Binding("Background"){RelativeSource=new System.Windows.Data.RelativeSource(System.Windows.Data.RelativeSourceMode.TemplatedParent)});border.SetBinding(Border.BorderBrushProperty,new System.Windows.Data.Binding("BorderBrush"){RelativeSource=new System.Windows.Data.RelativeSource(System.Windows.Data.RelativeSourceMode.TemplatedParent)});border.SetBinding(Border.BorderThicknessProperty,new System.Windows.Data.Binding("BorderThickness"){RelativeSource=new System.Windows.Data.RelativeSource(System.Windows.Data.RelativeSourceMode.TemplatedParent)});
        var presenter=new FrameworkElementFactory(typeof(ContentPresenter));presenter.SetValue(ContentPresenter.HorizontalAlignmentProperty,HorizontalAlignment.Center);presenter.SetValue(ContentPresenter.VerticalAlignmentProperty,VerticalAlignment.Center);border.AppendChild(presenter);
        var template=new ControlTemplate(typeof(Button)){VisualTree=border};
        var hover=new Trigger{Property=IsMouseOverProperty,Value=true};hover.Setters.Add(new Setter(Control.BorderBrushProperty,Accent));template.Triggers.Add(hover);
        var disabled=new Trigger{Property=IsEnabledProperty,Value=false};disabled.Setters.Add(new Setter(OpacityProperty,.55));template.Triggers.Add(disabled);b.Template=template;b.Click+=(_,_)=>action();return b;
    }
    void Row(UIElement item,double bottom=4){if(item is FrameworkElement e)e.Margin=new Thickness(0,0,0,bottom);content.Children.Add(item);LayoutRows++;}
    void Detail(string icon,string title,string value) {
        var g=Grid2(new GridLength(30),Star,Auto);Add(g,WeatherIcon(icon,22),0);Add(g,T(title),1);Add(g,T(value),2);Row(g,8);
    }
    void SolarDetail() {
        var g=Grid2(new GridLength(30),Auto,Star);
        Add(g,WeatherIcon("daylight",22),0);
        solarTitle=T("Durée du jour");solarTitle.Margin=new Thickness(0,0,7,0);solarTitle.TextTrimming=TextTrimming.None;
        solarValue=T(WeatherData.DaylightWithTimes(DateTime.Now,p.Latitude,p.Longitude,TimeZoneInfo.Local));
        solarValue.TextAlignment=TextAlignment.Right;solarValue.TextWrapping=TextWrapping.Wrap;solarValue.TextTrimming=TextTrimming.None;
        g.ToolTip="Horaires théoriques, en heure locale du système, pour un horizon dégagé (sans relief).";
        Add(g,solarTitle,1);Add(g,solarValue,2);Row(g,8);
    }
    public void Render(WeatherResult? result,bool busy,bool hourly){
        content.Children.Clear();solarTitle=null;solarValue=null;LayoutRows=0;ForecastCount=0;int digits=p.ShowDecimals?1:0;var f=result?.Forecast;
        var refreshButton=Button("\uE72C",refresh,false,true);refreshButton.IsEnabled=!busy;refreshButton.ToolTip="Actualiser les prévisions. Le cache du fournisseur reste respecté.";AutomationProperties.SetName(refreshButton,"Actualiser les prévisions");
        if(p.ShowTitle){var h=Grid2(Star,Auto);Add(h,T(p.Place,18,false,true),0);Add(h,refreshButton,1);Row(h,18);}
        var main=Grid2(new GridLength(90),Star,Auto,Auto);
        Add(main,WeatherIcon(f?.Symbol??"unknown",76),0);var conditions=new StackPanel{VerticalAlignment=VerticalAlignment.Center};var condition=T(f?.Condition??"Météo",24);condition.TextWrapping=TextWrapping.Wrap;conditions.Children.Add(condition);
        string age="Chargement…";if(result!=null&&result.Updated!=DateTimeOffset.MinValue){var n=Math.Max(0,(int)(DateTimeOffset.UtcNow-result.Updated).TotalMinutes);age=n<1?"À l’instant":n<60?$"Il y a {n} min":$"Il y a {n/60} h";}
        if(busy)age="Actualisation…";else if(!string.IsNullOrEmpty(result?.Message))age=result.Message;
        var info=T(age,14,true);info.TextWrapping=TextWrapping.Wrap;conditions.Children.Add(info);Add(main,conditions,1);
        var temp=new StackPanel{VerticalAlignment=VerticalAlignment.Center,HorizontalAlignment=HorizontalAlignment.Right};
        temp.Children.Add(T(WeatherData.Temperature(f?.Temperature,digits),26));
        if(f?.Daily.FirstOrDefault() is Day d){var range=T(WeatherData.Degrees(d.High,digits)+" / "+WeatherData.Degrees(d.Low,digits),15,true);range.HorizontalAlignment=HorizontalAlignment.Right;if(d.Partial)range.ToolTip="Minima et maxima disponibles pour le reste de la journée.";temp.Children.Add(range);}
        Add(main,temp,2);if(!p.ShowTitle)Add(main,refreshButton,3);Row(main,24);
        if(p.ShowDetails){Detail("pressure","Pression atmosphérique",f?.Pressure is double pr?WeatherData.Number(pr,digits)+" hPa":"—");Detail("humidity","Humidité",f?.Humidity is double hum?WeatherData.Number(hum,0)+" %":"—");Detail("wind","Vitesse du vent",f?.Wind is double wind?WeatherData.Number(wind,digits)+" km/h"+(string.IsNullOrEmpty(f.Direction)?"":" ("+f.Direction+")"):"—");}
        if(p.ShowDaylight)SolarDetail();
        if(p.ShowForecast){
            var tabs=Grid2(Star,Star);Add(tabs,Button("Quotidienne",()=>toggle(false),!hourly),0);Add(tabs,Button("Heure par heure",()=>toggle(true),hourly),1);tabs.Margin=new Thickness(0,5,0,7);Row(tabs,5);
            if(f!=null) {
                var forecasts=new UniformGrid{Rows=1,Columns=6};
                void Cell(DateTimeOffset when,string symbol,double t,double? low,bool partial) {
                    var c=new StackPanel{HorizontalAlignment=HorizontalAlignment.Stretch,Margin=new Thickness(0,1,0,2)};
                    void Center(TextBlock txt){txt.HorizontalAlignment=HorizontalAlignment.Center;c.Children.Add(txt);}
                    DateTime date=when.ToLocalTime().DateTime;Center(T(hourly?date.ToString("HH:mm"):WeatherData.DayLabel(date),15));
                    var image=WeatherIcon(symbol,40);image.Margin=new Thickness(0,4,0,8);c.Children.Add(image);
                    Center(T(WeatherData.Degrees(t,digits),17));
                    if(!hourly){Center(T(WeatherData.Degrees(low,digits),16,true));if(p.ShowDaylight)Center(T(WeatherData.DaylightText(date,p.Latitude),14,true));}
                    if(partial)c.ToolTip="Minima et maxima des heures restant à venir.";forecasts.Children.Add(c);ForecastCount++;
                }
                if(hourly){foreach(var v in f.Hourly)Cell(v.Time,v.Symbol,v.Temperature,null,false);}else foreach(var v in f.Daily)Cell(v.Time,v.Symbol,v.High,v.Low,v.Partial);
                Row(forecasts,2);
            }
        }
        // Le nombre inclut les lignes logiques du bulletin (titre, état, détails, onglets et cellules).
        LayoutRows+=ForecastCount;
    }
}
internal sealed class SettingsWindow:Window
{
    public Preferences? Result{get;private set;}
    internal TextBlock BlurLabel{get;}
    internal Slider BlurSlider{get;}
    internal Button HelpButton{get;}
    public SettingsWindow(Preferences p){
        Title="Configurer Mirivue Météo";Width=495;SizeToContent=SizeToContent.Height;ResizeMode=ResizeMode.NoResize;WindowStartupLocation=WindowStartupLocation.CenterOwner;ShowInTaskbar=false;
        var root=new StackPanel{Margin=new Thickness(16),Orientation=Orientation.Vertical};Content=root;
        TextBox Input(string title,string value){root.Children.Add(new TextBlock{Text=title,Margin=new Thickness(0,4,0,2)});var input=new TextBox{Text=value,Padding=new Thickness(5)};root.Children.Add(input);return input;}
        CheckBox Check(string label,bool value){var c=new CheckBox{Content=label,IsChecked=value,Margin=new Thickness(0,4,0,2)};root.Children.Add(c);return c;}
        var place=Input("Lieu",p.Place);var lat=Input("Latitude (−90 à 90)",p.Latitude);var lon=Input("Longitude (−180 à 180)",p.Longitude); var alt=Input("Altitude (m)",p.Altitude.ToString(CultureInfo.InvariantCulture));
        var title=Check("Afficher le nom du lieu",p.ShowTitle);var details=Check("Afficher pression, humidité et vent",p.ShowDetails);var daylight=Check("Afficher la durée du jour",p.ShowDaylight);var forecast=Check("Afficher les prévisions",p.ShowForecast);var decimals=Check("Afficher une décimale",p.ShowDecimals);
        root.Children.Add(new TextBlock{Text="Fond du widget",Margin=new Thickness(0,7,0,3)});
        var background=new ComboBox{ItemsSource=new[]{"Standard","Aucun fond","Verre dépoli"},SelectedIndex=p.Background};root.Children.Add(background);
        BlurLabel=new TextBlock{Text=$"Intensité du flou du fond d’écran : {p.Intensity} %",Margin=new Thickness(0,5,0,0),TextWrapping=TextWrapping.Wrap};root.Children.Add(BlurLabel);
        var tint=new Slider{Minimum=0,Maximum=100,Value=p.Intensity,TickFrequency=5,IsSnapToTickEnabled=true,AutoToolTipPlacement=AutoToolTipPlacement.TopLeft,AutoToolTipPrecision=0,IsMoveToPointEnabled=true}; BlurSlider=tint; AutomationProperties.SetName(tint,"Intensité du flou en pourcentage"); tint.ValueChanged+=(_,e)=>BlurLabel.Text=$"Intensité du flou du fond d’écran : {(int)e.NewValue} %";root.Children.Add(tint);  
        root.Children.Add(new TextBlock{Text="Largeur du widget",Margin=new Thickness(0,5,0,0)});var width=new Slider{Minimum=400,Maximum=850,Value=p.Width,TickFrequency=10,IsSnapToTickEnabled=true};root.Children.Add(width);
        var top=Check("Toujours au premier plan",p.Topmost);
        var credits=new TextBlock{Text="Données : MET Norway (CC BY 4.0). Prévisions agrégées localement ; durée théorique du jour. Icônes MET Norway (MIT).",TextWrapping=TextWrapping.Wrap,FontSize=12,Margin=new Thickness(0,8,0,4)};root.Children.Add(credits);
        var links=new TextBlock();foreach(var pair in new[]{("MET Norway","https://api.met.no/doc/License"),("Licence CC BY 4.0","https://creativecommons.org/licenses/by/4.0/")}) {var hyperlink=new System.Windows.Documents.Hyperlink(new System.Windows.Documents.Run(pair.Item1)){NavigateUri=new Uri(pair.Item2)};hyperlink.RequestNavigate+=(_,e)=>Process.Start(new ProcessStartInfo(e.Uri.AbsoluteUri){UseShellExecute=true});links.Inlines.Add(hyperlink);links.Inlines.Add("   ");}root.Children.Add(links);
        var actions=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right,Margin=new Thickness(0,10,0,0)};
        HelpButton=new Button{Content="Aide…",Padding=new Thickness(14,5,14,5),Margin=new Thickness(0,0,8,0)};
        HelpButton.Click+=(_,_)=>new HelpWindow(PackageSupport.HasIdentity){Owner=this}.ShowDialog();actions.Children.Add(HelpButton);
        var ok=new Button{Content="Enregistrer",IsDefault=true,Padding=new Thickness(14,5,14,5)};var cancel=new Button{Content="Annuler",IsCancel=true,Padding=new Thickness(14,5,14,5),Margin=new Thickness(8,0,0,0)};actions.Children.Add(ok);actions.Children.Add(cancel);root.Children.Add(actions);
        ok.Click+=(_,_)=>{
            try{
                if(!int.TryParse(alt.Text,out int altitude)||string.IsNullOrWhiteSpace(place.Text)||place.Text.Trim().Length>80)throw new FormatException("Lieu ou altitude invalide");
                var newPrefs=new Preferences{Place=place.Text.Trim(),Latitude=lat.Text.Trim(),Longitude=lon.Text.Trim(),Altitude=altitude,ShowTitle=title.IsChecked==true,ShowDetails=details.IsChecked==true,ShowDaylight=daylight.IsChecked==true,ShowForecast=forecast.IsChecked==true,ShowDecimals=decimals.IsChecked==true,Background=background.SelectedIndex,Intensity=(int)tint.Value,Width=width.Value,Topmost=top.IsChecked==true,Left=p.Left,Top=p.Top};
                _=newPrefs.Key;Result=newPrefs;DialogResult=true;
            }catch(FormatException e){MessageBox.Show(e.Message,"Coordonnées",MessageBoxButton.OK,MessageBoxImage.Warning);}
        };
    }
}

internal sealed class HelpWindow:Window
{
    internal TextBlock Body{get;}
    public HelpWindow(bool packaged){
        Title="Aide — Mirivue Météo";Width=455;SizeToContent=SizeToContent.Height;ResizeMode=ResizeMode.NoResize;WindowStartupLocation=WindowStartupLocation.CenterOwner;ShowInTaskbar=false;
        var root=new StackPanel{Margin=new Thickness(18)};Content=root;
        root.Children.Add(new TextBlock{Text="Lancement à l’ouverture de session",FontSize=17,FontWeight=FontWeights.SemiBold,TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,0,0,10)});
        Body=new TextBlock{TextWrapping=TextWrapping.Wrap,Text=packaged?
            "1. Ouvre les paramètres de Windows (Win + I).\n2. Va dans Applications → Démarrage.\n3. Active Mirivue Météo.\n\nPour désactiver le lancement automatique, désactive la même option. Si tu utilisais l’ancienne version portable, retire son raccourci de démarrage avant d’activer celui de la version Store.":
            "Pour lancer la version portable à l’ouverture de session, crée un raccourci vers MeteoWindows.exe. Ouvre Win + R, saisis shell:startup, puis place le raccourci dans le dossier. Pour arrêter le lancement automatique, retire uniquement ce raccourci."};
        root.Children.Add(Body);
        root.Children.Add(new TextBlock{Text="Astuce : un clic droit sur le widget ou son icône dans la zone de notification permet d’accéder aux réglages et de quitter l’application.",TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,12,0,10)});
        var close=new Button{Content="Fermer",IsDefault=true,IsCancel=true,Padding=new Thickness(16,6,16,6),HorizontalAlignment=HorizontalAlignment.Right};
        close.Click+=(_,_)=>Close();root.Children.Add(close);
    }
}
