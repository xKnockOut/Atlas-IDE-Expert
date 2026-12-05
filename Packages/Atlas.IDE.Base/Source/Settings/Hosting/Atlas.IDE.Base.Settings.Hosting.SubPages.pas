unit Atlas.IDE.Base.Settings.Hosting.SubPages;

// Unterseiten von Tools › Optionen › Atlas (INTAAddInOptions, #227): Der Punkt
// in der Überschrift („Atlas.Snippets“) hängt die Seite unter „Atlas“.
// „Snippets“ (#51): Code-Vorlagen ansehen, eigene anlegen, bearbeiten und
// löschen; gespeichert wird beim Schließen mit OK.
// „Tastenkonflikte“ (#494): Wer welche Taste belegt, fragt die Seite über
// IAtlasKeyBindings.Owner ab (Vertrag von Base); nach dem Speichern belegt die Komposition die Tasten
// über Settings.OnChanged neu. Gespeichert wird nicht hier, sondern gesammelt
// mit den übrigen Knoten des Dialogs (OnClosed, #2372).
// „Server“ (#227): globale und Projekt-Einstellungen des Servers im Dialog,
// Index-Cache über TAtlasIdeServerActions (Baseline und Unterdrückungen: Modul Prüfregeln, #1755).

interface

uses
  System.SysUtils,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.SnippetsPage,
  Atlas.IDE.Base.Settings.Hosting.Keys,
  Atlas.IDE.Base.Settings.Hosting.ServerPage;

type
  /// <summary>Ein Knoten des Optionsdialogs ist geschlossen (#2372): ABefore ist der Stand beim Öffnen, AAfter der
  /// mit den Werten der Seite. Gespeichert wird danach einmal für alle Knoten.</summary>
  TAtlasSettingsClosed = reference to procedure(AAccepted: Boolean; const ABefore, AAfter: TAtlasPluginSettings);

  /// <summary>Seite „Snippets“ (#51).</summary>
  TAtlasSnippetOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasSnippetsPage;
    FIdeTemplateFolder: TFunc<string>;
    FSnippetFolder: TFunc<string>;
    procedure LoadPage(APage: TAtlasSnippetsPage);
  public
    /// <summary>AIdeTemplateFolder: Ordner der Live Templates der IDE (#487); ASnippetFolder: Ordner der eigenen
    /// Code-Vorlagen. Nicht gesetzt: ''.</summary>
    constructor Create(const AIdeTemplateFolder, ASnippetFolder: TFunc<string>);
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

  /// <summary>Seite „Tastenkonflikte“ (#494).</summary>
  TAtlasKeysOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasKeysPage;
    FOnClosed: TAtlasSettingsClosed;
    /// <summary>Stand beim Anlegen der Seite.</summary>
    FLoaded: TAtlasPluginSettings;
    procedure LoadPage(APage: TAtlasKeysPage);
  public
    /// <summary>AOnClosed bekommt beim Schließen beide Stände; nicht gesetzt: nichts wird gespeichert.</summary>
    constructor Create(const AOnClosed: TAtlasSettingsClosed);
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

  /// <summary>Seite „Server“ (#227).</summary>
  TAtlasServerOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasServerPage;
    procedure LoadPage(APage: TAtlasServerPage);
  public
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

/// <summary>Ergebnis eines Hakens; '' ohne Haken.</summary>
function HookText(const AHook: TFunc<string>): string;

implementation

uses
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Settings.Hosting.NodeFrame,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Completion.LiveTemplates,
  Atlas.Plugin.Completion.SnippetCatalog,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts;

function HookText(const AHook: TFunc<string>): string;
begin
  Result := '';
  if Assigned(AHook) then
  begin
    Result := AHook();
  end;
end;

{ TAtlasSnippetOptions }

constructor TAtlasSnippetOptions.Create(const AIdeTemplateFolder, ASnippetFolder: TFunc<string>);
begin
  inherited Create;
  FIdeTemplateFolder := AIdeTemplateFolder;
  FSnippetFolder := ASnippetFolder;
end;

function TAtlasSnippetOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasSnippetOptions.GetCaption: string;
begin
  Result := 'Atlas.Snippets';
end;

function TAtlasSnippetOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasSnippetsPage;
end;

procedure TAtlasSnippetOptions.LoadPage(APage: TAtlasSnippetsPage);
var
  mIde, mOwn: TAtlasSnippetList;
  mStats: TAtlasLiveTemplateStats;
  mErrors: TArray<string>;
begin
  FPage := APage;
  mIde := nil;
  if TAtlasSettings.Current.ImportIdeTemplates then
  begin
    mIde := TAtlasLiveTemplates.LoadFolder(HookText(FIdeTemplateFolder), mStats);
  end;
  mOwn := TAtlasSnippets.LoadFolder(HookText(FSnippetFolder), mErrors);
  FPage.Load(TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, mIde, mOwn));
end;

procedure TAtlasSnippetOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasSnippetsPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasSnippetsPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasSnippetOptions.DialogClosed(Accepted: Boolean);
begin
  try
    if Accepted and (FPage <> nil) and (FPage.Catalog <> nil) and FPage.Catalog.Modified then
    begin
      FPage.Catalog.Save(HookText(FSnippetFolder));
    end;
    FPage := nil;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

function TAtlasSnippetOptions.ValidateContents: Boolean;
var
  mMessage: string;
begin
  Result := True;
  if FPage = nil then
  begin
    Exit;
  end;
  mMessage := FPage.Validate;
  if mMessage <> '' then
  begin
    ShowMessage(mMessage);
    Result := False;
  end;
end;

function TAtlasSnippetOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasSnippetOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

{ TAtlasKeysOptions }

constructor TAtlasKeysOptions.Create(const AOnClosed: TAtlasSettingsClosed);
begin
  inherited Create;
  FOnClosed := AOnClosed;
end;

function TAtlasKeysOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasKeysOptions.GetCaption: string;
begin
  // Punkt: Unterseite von „Atlas“.
  Result := 'Atlas.' + TAtlasStrings.Text(TAtlasTextId.KeysTitle);
end;

function TAtlasKeysOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasKeysPage;
end;

procedure TAtlasKeysOptions.LoadPage(APage: TAtlasKeysPage);
var
  mBindings: IAtlasKeyBindings;
begin
  FPage := APage;
  FLoaded := TAtlasSettings.Stored;
  FPage.LoadFrom(FLoaded);
  if TAtlasSettingsHost.First(IAtlasKeyBindings, mBindings) then
  begin
    FPage.OwnerOf :=
      function(AShortCut: Word): string
      begin
        Result := mBindings.Owner(AShortCut);
      end;
    FPage.ShowForeignCompletions(mBindings.ForeignCompletions);
  end;
end;

procedure TAtlasKeysOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasKeysPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasKeysPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasKeysOptions.DialogClosed(Accepted: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  try
    if (FPage <> nil) and Assigned(FOnClosed) then
    begin
      mSettings := FLoaded;
      FPage.SaveTo(mSettings);
      FOnClosed(Accepted, FLoaded, mSettings);
    end;
    FPage := nil;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

function TAtlasKeysOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasKeysOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasKeysOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

{ TAtlasServerOptions }

function TAtlasServerOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasServerOptions.GetCaption: string;
begin
  // Punkt: Unterseite von „Atlas“.
  Result := 'Atlas.' + TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageTitle);
end;

function TAtlasServerOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasServerPage;
end;

procedure TAtlasServerOptions.LoadPage(APage: TAtlasServerPage);
begin
  FPage := APage;
  FPage.OnEditGlobal :=
    procedure
    begin
      TAtlasProjectSettings.ExecuteGlobal;
    end;
  FPage.OnEditProject :=
    procedure
    begin
      TAtlasProjectSettings.Execute;
    end;
  FPage.OnClearCache :=
    function: string
    begin
      Result := TAtlasIdeServerActions.ClearCache;
    end;
  FPage.Reload;
end;

procedure TAtlasServerOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasServerPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasServerPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasServerOptions.DialogClosed(Accepted: Boolean);
begin
  FPage := nil;
end;

function TAtlasServerOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasServerOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasServerOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

end.
