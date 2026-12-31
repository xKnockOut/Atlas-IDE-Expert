/// <summary>Modulklasse der Hilfe: F1 zu Atlas-Elementen und die Beiträge des Fensters „Atlas-Doku“.</summary>
/// <remarks>
/// Modulklasse der Hilfe (#1886): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Help.Shell.Composition) über den Scope des Moduls bereitstellt:
/// - IAtlasHelpProvider (Atlas.IDE.Base.Foundation.Help): Base fragt ihn bei F1 in Atlas-Fenstern und auf der
///   Optionsseite (TAtlasIdeHelp).
/// - IAtlasKeySource: F1 im Editor mit Rückfall. Steht die Einfügemarke auf einem Atlas-Befund, öffnet F1 dessen
///   Regelseite; sonst geht die Taste an die Hilfe der IDE.
/// - Befehle (Palette), Menüeinträge, Einstellungen, Thema und gespeicherte Dateien für das Fenster „Atlas-Doku“
///   (#2430); was sie tun, reicht die Shell als TAtlasHelpModuleParts herein.
/// Ziele, Seiten und die Regel an der Einfügemarke reicht die Shell (Atlas.IDE.Help.Shell.Composition) als
/// Methodenreferenzen im Konstruktor; die Modulklasse kennt keine Unit des Features.</remarks>
unit Atlas.IDE.Help.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Help;

type
  /// <summary>Hilfe zu einem Element: Seite vorhanden bzw. Seite geöffnet.</summary>
  TAtlasHelpTopicFunc = TFunc<TAtlasHelpTopic, Boolean>;

  /// <summary>Beiträge des Fensters „Atlas-Doku“ (#2430), die die Shell füllt; jedes Feld darf fehlen.</summary>
  TAtlasHelpModuleParts = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
    FileSaved: TProc<string>;
  end;

  TAtlasHelpModule = class(TInterfacedObject, IAtlasModule, IAtlasHelpProvider, IAtlasKeySource,
    IAtlasCommandSource, IAtlasMenuSource, IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasFollowsSaves)
  public const
    cModuleId = 'atlas.help';
    cSwitch = 'help';
    cFindingKeyId = 'Atlas.HelpFinding';
  private
    FName: string;
    FActive: Boolean;
    FHasHelp: TAtlasHelpTopicFunc;
    FShowHelp: TAtlasHelpTopicFunc;
    FFindingHelp: TFunc<Boolean>;
    FKeyCaption: string;
    FContributions: TAtlasHelpModuleParts;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module);
    /// AHasHelp/AShowHelp: Seite zu einem Element; AFindingHelp: F1 am Befund (False = Taste an die IDE);
    /// AKeyCaption: Name der Taste in der Tastenübersicht; AParts: Beiträge des Fensters „Atlas-Doku“.</summary>
    constructor Create(const AName: string; const AHasHelp, AShowHelp: TAtlasHelpTopicFunc;
      const AFindingHelp: TFunc<Boolean>; const AKeyCaption: string; const AParts: TAtlasHelpModuleParts);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
    /// <inheritdoc/>
    function ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
    /// <inheritdoc/>
    function Keys: TArray<TAtlasModuleKey>;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <summary>Teile freigeben (beim Abmelden, Regel 3): danach erreichen Themenwechsel und gespeicherte
    /// Dateien die Shell nicht mehr. Die Hilfeseiten löst die Shell selbst.</summary>
    procedure ReleaseParts;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Menus,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasHelpModule }

constructor TAtlasHelpModule.Create(const AName: string; const AHasHelp, AShowHelp: TAtlasHelpTopicFunc;
  const AFindingHelp: TFunc<Boolean>; const AKeyCaption: string; const AParts: TAtlasHelpModuleParts);
begin
  inherited Create;
  FName := AName;
  FContributions := AParts;
  FHasHelp := AHasHelp;
  FShowHelp := AShowHelp;
  FFindingHelp := AFindingHelp;
  FKeyCaption := AKeyCaption;
end;

function TAtlasHelpModule.Info: TAtlasModuleInfo;
begin
  // Nur Verweise auf die Doku, kein Editoreingriff: auch im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasHelpModule.Start;
begin
  FActive := True;
end;

procedure TAtlasHelpModule.Stop;
begin
  FActive := False;
end;

function TAtlasHelpModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasHelpModule.HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := FActive and FHasHelp(ATopic);
end;

function TAtlasHelpModule.ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := FActive and FShowHelp(ATopic);
end;

function TAtlasHelpModule.Keys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  mKey := Default(TAtlasModuleKey);
  mKey.Id := cFindingKeyId;
  mKey.Caption := FKeyCaption;
  mKey.Key := ShortCut(VK_F1, []);
  // Vorrang vor der Hilfe der IDE, aber nur auf einem Befund: ohne Befund geht F1 weiter (Attempt = False).
  mKey.Priority := TAtlasKeyPriority.Take;
  mKey.Attempt := FFindingHelp;
  Result := [mKey];
end;

function TAtlasHelpModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := nil;
  if Assigned(FContributions.Commands) then
  begin
    Result := FContributions.Commands();
  end;
end;

function TAtlasHelpModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := nil;
  if Assigned(FContributions.MenuEntries) then
  begin
    Result := FContributions.MenuEntries();
  end;
end;

procedure TAtlasHelpModule.ApplySettings;
begin
  if Assigned(FContributions.ApplySettings) then
  begin
    FContributions.ApplySettings();
  end;
end;

procedure TAtlasHelpModule.ThemeChanged;
begin
  if Assigned(FContributions.ThemeChanged) then
  begin
    FContributions.ThemeChanged();
  end;
end;

procedure TAtlasHelpModule.FileSaved(const AFileName: string);
begin
  if FActive and Assigned(FContributions.FileSaved) then
  begin
    FContributions.FileSaved(AFileName);
  end;
end;

procedure TAtlasHelpModule.ReleaseParts;
begin
  FContributions := Default(TAtlasHelpModuleParts);
end;

end.
