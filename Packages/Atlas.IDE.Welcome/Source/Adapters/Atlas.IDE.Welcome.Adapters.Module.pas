/// <summary>Modulklasse der Willkommensseite: Befehle, Menüeinträge, Einstellungen und Thema für die laufende
/// Seite.</summary>
/// <remarks>
/// Modulklasse der Willkommensseite (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Welcome.Shell.Composition) über den Scope des Moduls bereitstellt:
/// - die Befehle der Seite (Palette und Atlas-Menü): Atlas-Start, Layout anwenden und zurücksetzen, Seite anpassen
///   (#767), „Neu in Atlas“ (#756), Projekt einrichten (#759) und Weiterarbeiten (#755),
/// - die Einträge im Atlas-Menü und unter Ansicht › Atlas,
/// - Einstellungen und Thema an die laufende Seite.
/// Die laufende Seite und ihre Bereiche baut die Shell (TAtlasIdeWelcomeStartup); sie reicht den Zugriff darauf
/// und die Texte als TAtlasWelcomeModuleHooks herein, weil ein Adapter weder Shell noch Seite einbindet.</remarks>
unit Atlas.IDE.Welcome.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Zugriff der Modulklasse auf die laufende Seite und ihre Texte (von der Shell).</summary>
  TAtlasWelcomeModuleHooks = record
    /// <summary>Die Seite läuft.</summary>
    HasPage: TFunc<Boolean>;
    CanCustomize: TFunc<Boolean>;
    /// <summary>Atlas-Bereiche auf der Willkommensseite der IDE sind eingeschaltet, mit (True) bzw. ohne das
    /// Atlas-Layout.</summary>
    IdePageWith: TFunc<Boolean, Boolean>;
    ShowStart: TProc;
    ApplyLayout: TProc;
    ResetLayout: TProc;
    Customize: TProc;
    ShowNews: TProc<TAtlasWhatsNewView>;
    Sync: TProc;
    ThemeChanged: TProc;
    HasNews: TFunc<Boolean>;
    SetupActive: TFunc<Boolean>;
    AskSetup: TFunc<Boolean>;
    ResumeLatest: TProc;
    /// <summary>Text eines Befehls (Id) bzw. des Untermenüs im Atlas-Menü (cMenuSection).</summary>
    Caption: TFunc<string, string>;
  end;

  TAtlasWelcomeModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasAppliesSettings, IAtlasFollowsTheme)
  public const
    cModuleId = 'atlas.welcome';
    cSwitch = 'welcome';
    cStartId = 'Atlas.WelcomeStart';
    cApplyId = 'Atlas.WelcomeApply';
    cResetId = 'Atlas.WelcomeReset';
    cCustomizeId = 'Atlas.WelcomeCustomize';
    cNewsId = 'Atlas.WhatsNew';
    cAllNewsId = 'Atlas.WhatsNewAll';
    cSetupId = 'Atlas.ProjectSetup';
    cContinueId = 'Atlas.Continue';
    cMenuSection = 'menu';
  private
    FName: string;
    FActive: Boolean;
    FHooks: TAtlasWelcomeModuleHooks;
    /// <summary>Befehl AId mit Text aus den Haken, Ausführung ARun und Sichtbarkeit AVisible.</summary>
    function Command(const AId: string; const ARun: TProc; const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
    /// <summary>Eintrag für den Befehl ACommandId im Untermenü Willkommensseite des Atlas-Menüs.</summary>
    function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
    /// <summary>Ist die Willkommensseite eingeschaltet und angelegt?</summary>
    function ShownPage: Boolean;
    /// <summary>Befehl „Layout anwenden“ sichtbar: Bereiche auf der Seite der IDE, noch mit deren Layout.</summary>
    function ApplyVisible: Boolean;
    /// <summary>Befehl „Layout zurücksetzen“ sichtbar: Bereiche auf der Seite der IDE im Atlas-Layout.</summary>
    function ResetVisible: Boolean;
    /// <summary>Befehl „Seite anpassen“ sichtbar: Seite angelegt und eigenes Layout erlaubt.</summary>
    function CustomizeVisible: Boolean;
    /// <summary>Befehl „Projekt einrichten“ sichtbar: Der Bereich ist gerade aktiv.</summary>
    function SetupVisible: Boolean;
    /// <summary>Zeigt Atlas-Start, wenn die Seite eingeschaltet ist.</summary>
    procedure ShowStart;
    /// <summary>Wendet das Layout der Seite an, wenn die Seite eingeschaltet ist.</summary>
    procedure ApplyLayout;
    /// <summary>Setzt das Layout der IDE zurück, auch bei abgeschalteter Seite.</summary>
    procedure ResetLayout;
    /// <summary>Schaltet den Bearbeitungsmodus der Seite ein (Seite anpassen).</summary>
    procedure Customize;
    /// <summary>Zeigt „Neu in Atlas“ in der Ansicht AView, wenn Seite und Neuigkeiten vorhanden sind.</summary>
    procedure ShowNews(AView: TAtlasWhatsNewView);
    /// <summary>Zeigt „Neu in Atlas“ mit den Neuigkeiten der aktuellen Version.</summary>
    procedure ShowCurrentNews;
    /// <summary>Zeigt „Neu in Atlas“ mit allen Versionen.</summary>
    procedure ShowAllNews;
    /// <summary>Stellt die Frage zur Projekt-Einrichtung erneut und zeigt danach Atlas-Start.</summary>
    procedure AskSetup;
    /// <summary>Setzt den obersten Arbeitsstand fort (Weiterarbeiten).</summary>
    procedure ContinueLatest;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AHooks: TAtlasWelcomeModuleHooks);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.Plugin.Settings.Access;

{ Sichtbarkeit wie früher im Atlas-Menü }

function PageVisible: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage;
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

{ TAtlasWelcomeModule }

constructor TAtlasWelcomeModule.Create(const AName: string; const AHooks: TAtlasWelcomeModuleHooks);
begin
  inherited Create;
  FName := AName;
  FHooks := AHooks;
end;

function TAtlasWelcomeModule.Command(const AId: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := FHooks.Caption(AId);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

function TAtlasWelcomeModule.AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := FHooks.Caption(cMenuSection);
end;

function TAtlasWelcomeModule.ShownPage: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage and FHooks.HasPage();
end;

function TAtlasWelcomeModule.ApplyVisible: Boolean;
begin
  Result := FHooks.IdePageWith(False);
end;

function TAtlasWelcomeModule.ResetVisible: Boolean;
begin
  Result := FHooks.IdePageWith(True);
end;

function TAtlasWelcomeModule.CustomizeVisible: Boolean;
begin
  Result := FHooks.HasPage() and FHooks.CanCustomize();
end;

function TAtlasWelcomeModule.SetupVisible: Boolean;
begin
  Result := FHooks.SetupActive();
end;

procedure TAtlasWelcomeModule.ShowStart;
begin
  if ShownPage then
  begin
    FHooks.ShowStart();
  end;
end;

procedure TAtlasWelcomeModule.ApplyLayout;
begin
  if ShownPage then
  begin
    FHooks.ApplyLayout();
  end;
end;

procedure TAtlasWelcomeModule.ResetLayout;
begin
  // Auch bei abgeschalteter Seite: Das Layout der IDE soll sich immer zurückholen lassen.
  if FHooks.HasPage() then
  begin
    FHooks.ResetLayout();
  end;
end;

procedure TAtlasWelcomeModule.Customize;
begin
  if FHooks.HasPage() then
  begin
    FHooks.Customize();
  end;
end;

procedure TAtlasWelcomeModule.ShowNews(AView: TAtlasWhatsNewView);
begin
  if ShownPage and FHooks.HasNews() then
  begin
    FHooks.ShowNews(AView);
  end;
end;

procedure TAtlasWelcomeModule.ShowCurrentNews;
begin
  ShowNews(TAtlasWhatsNewView.Current);
end;

procedure TAtlasWelcomeModule.ShowAllNews;
begin
  ShowNews(TAtlasWhatsNewView.All);
end;

procedure TAtlasWelcomeModule.AskSetup;
begin
  if not FHooks.HasPage() or not FHooks.SetupActive() then
  begin
    Exit;
  end;
  if FHooks.AskSetup() then
  begin
    FHooks.ShowStart();
  end;
end;

procedure TAtlasWelcomeModule.ContinueLatest;
begin
  if FHooks.HasPage() then
  begin
    FHooks.ResumeLatest();
  end;
end;

function TAtlasWelcomeModule.Info: TAtlasModuleInfo;
begin
  // Die Seite startet keinen Server und liest nur lokale Daten: auch im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasWelcomeModule.Start;
begin
  FActive := True;
end;

procedure TAtlasWelcomeModule.Stop;
begin
  FActive := False;
end;

function TAtlasWelcomeModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasWelcomeModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(cStartId, ShowStart, PageVisible),
    Command(cApplyId, ApplyLayout, ApplyVisible),
    Command(cResetId, ResetLayout, ResetVisible),
    Command(cCustomizeId, Customize, CustomizeVisible),
    Command(cNewsId, ShowCurrentNews, PageVisible),
    Command(cAllNewsId, ShowAllNews, PageVisible),
    // Bereich „Projekt für Atlas einrichten“ (#759): Frage erneut stellen.
    Command(cSetupId, AskSetup, SetupVisible),
    // Bereich „Weiterarbeiten“ (#755): obersten Arbeitsstand fortsetzen.
    Command(cContinueId, ContinueLatest, nil)];
end;

function TAtlasWelcomeModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  // Atlas-Start auch unter Ansicht › Atlas; im Atlas-Menü im Untermenü Willkommensseite.
  Result := [
    AtlasEntry(cStartId),
    AtlasEntry(cApplyId),
    AtlasEntry(cResetId),
    MenuEntry(cStartId, TAtlasMenuPlace.ViewMenu)];
end;

procedure TAtlasWelcomeModule.ApplySettings;
begin
  if FHooks.HasPage() then
  begin
    FHooks.Sync();
  end;
end;

procedure TAtlasWelcomeModule.ThemeChanged;
begin
  if FHooks.HasPage() then
  begin
    FHooks.ThemeChanged();
  end;
end;

end.
