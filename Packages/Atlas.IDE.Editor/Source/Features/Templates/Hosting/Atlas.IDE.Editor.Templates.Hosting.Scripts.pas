/// <summary>Code-Vorlagen mit Atlas-Platzhaltern im Editor: mitgelieferte Vorlagen und „Atlas-Vorlage einfügen
/// …“.</summary>
/// <remarks>
/// Code-Vorlagen mit Atlas-Platzhaltern (#2656) im Editor:
/// - Mitgelieferte Vorlagen (atodo, atest, afield): mit editor.templateScripts.builtins als XML in
///   %LOCALAPPDATA%\Atlas\codetemplates und über LoadTemplates geladen; aus nimmt sie wieder heraus
///   (RemoveTemplate). Kopien des Nutzers in seinem Vorlagenordner bleiben, wie sie sind.
/// - „Atlas-Vorlage einfügen …“: Auswahl der geladenen Vorlagen mit Skript „atlas“, eingefügt über InsertCode.
/// Die Skripte selbst wertet Atlas.IDE.Editor.Templates.Adapters.Scripts für die Engine „atlas“ von Base aus.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Templates.Hosting.Scripts;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Editor.Templates.Contract;

type
  /// <summary>Vorlagen der IDE mit Skript „atlas“.</summary>
  TAtlasIdeTemplateScripts = class(TAtlasAliveObject)
  private
    FRules: IAtlasTemplateRules;
    FMessage: TProc<string>;
    /// <summary>Ordner der mitgelieferten Vorlagen in den lokalen Anwendungsdaten.</summary>
    class function BuiltinFolder: string; static;
    /// <summary>Mitgelieferte Vorlagen in ihren Ordner schreiben und bei der IDE laden.</summary>
    procedure LoadBuiltins;
    /// <summary>AText in die Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Aus dem Ordner geladene Vorlagen aus der IDE nehmen.</summary>
    class procedure RemoveBuiltins; static;
  public
    /// <summary>ARules rechnet, AMessage schreibt eine Zeile in die Meldungsansicht. Legt die
    /// mitgelieferten Vorlagen an.</summary>
    constructor Create(const ARules: IAtlasTemplateRules; const AMessage: TProc<string>);
    /// <summary>editor.templateScripts an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Mitgelieferte Vorlagen nach editor.templateScripts(.builtins) laden bzw. herausnehmen.</summary>
    procedure ApplySettings;
    /// <summary>„Atlas-Vorlage einfügen …“.</summary>
    procedure InsertChosen;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  ToolsAPI,
  CodeTemplateAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Forms.Choice,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Templates.Hosting.Settings,
  Atlas.IDE.Editor.Templates.Hosting.Texts,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

/// <summary>Skriptsprachen der Skripte einer Vorlage.</summary>
function ScriptLanguages(const ATemplate: IOTACodeTemplate): TArray<string>;
var
  mIndex: Integer;
  mScript: IOTACodeTemplateScript;
begin
  Result := nil;
  for mIndex := 0 to ATemplate.ScriptCount - 1 do
  begin
    mScript := ATemplate.Script[mIndex];
    if mScript <> nil then
    begin
      Result := Result + [string(mScript.ScriptLanguage)];
    end;
  end;
end;

function TemplateServices(out AServices: IOTACodeTemplateServices): Boolean;
begin
  Result := Supports(BorlandIDEServices, IOTACodeTemplateServices, AServices);
end;

{ TAtlasIdeTemplateScripts }

constructor TAtlasIdeTemplateScripts.Create(const ARules: IAtlasTemplateRules; const AMessage: TProc<string>);
begin
  inherited Create;
  FRules := ARules;
  FMessage := AMessage;
  ApplySettings;
end;

procedure TAtlasIdeTemplateScripts.Say(const AText: string);
begin
  if Assigned(FMessage) then
  begin
    FMessage(AText);
  end;
end;

class function TAtlasIdeTemplateScripts.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.TemplateScripts;
end;

class function TAtlasIdeTemplateScripts.BuiltinFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'codetemplates');
end;

/// <summary>Stellen der geladenen Vorlagen aus AFolder, absteigend (zum Herausnehmen).</summary>
function LoadedFrom(const AServices: IOTACodeTemplateServices; const AFolder: string): TArray<Integer>;
var
  mIndex: Integer;
  mTemplate: IOTACodeTemplate;
begin
  Result := nil;
  for mIndex := AServices.CodeObjectCount - 1 downto 0 do
  begin
    mTemplate := AServices.CodeObjects[mIndex];
    if (mTemplate <> nil) and TPathKeys.Same(ExtractFileDir(mTemplate.FileName), AFolder) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

procedure TAtlasIdeTemplateScripts.LoadBuiltins;
var
  mServices: IOTACodeTemplateServices;
  mFolder, mLanguage, mFileName: string;
  mFile: TAtlasTemplateFile;
begin
  if not TemplateServices(mServices) then
  begin
    Exit;
  end;
  mFolder := BuiltinFolder;
  ForceDirectories(mFolder);
  mLanguage := 'en';
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    mLanguage := 'de';
  end;
  for mFile in FRules.Builtins(mLanguage) do
  begin
    mFileName := TPath.Combine(mFolder, mFile.FileName);
    if not FileExists(mFileName) or (TFile.ReadAllText(mFileName, TEncoding.UTF8) <> mFile.Xml) then
    begin
      // Atomar wie alle Dateien von Atlas: Die IDE lädt die Vorlagen aus diesem Ordner, auch eine zweite.
      TAtlasTextFile.Replace(mFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(mFile.Xml));
    end;
  end;
  // Schon geladen (zweites Anmelden in derselben Sitzung): neu laden, damit Änderungen gelten.
  RemoveBuiltins;
  mServices.LoadTemplates(mFolder);
end;

class procedure TAtlasIdeTemplateScripts.RemoveBuiltins;
var
  mServices: IOTACodeTemplateServices;
  mIndex: Integer;
begin
  if not TemplateServices(mServices) then
  begin
    Exit;
  end;
  for mIndex in LoadedFrom(mServices, BuiltinFolder) do
  begin
    mServices.RemoveTemplate(mServices.CodeObjects[mIndex]);
  end;
end;

procedure TAtlasIdeTemplateScripts.ApplySettings;
begin
  if FRules = nil then
  begin
    Exit;
  end;
  try
    if Enabled and TAtlasTemplatesSettings.Current.TemplateBuiltins then
    begin
      LoadBuiltins;
    end
    else
    begin
      RemoveBuiltins;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Code-Vorlagen: mitgelieferte Vorlagen: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

/// <summary>Geladene Vorlagen mit Skript „atlas“: ihre Stellen in AServices und die Zeilen der Auswahl.</summary>
procedure CollectAtlasTemplates(const AServices: IOTACodeTemplateServices; const ARules: IAtlasTemplateRules;
  out AIndexes: TArray<Integer>; out AItems: TArray<string>);
var
  mIndex: Integer;
  mTemplate: IOTACodeTemplate;
begin
  AIndexes := nil;
  AItems := nil;
  for mIndex := 0 to AServices.CodeObjectCount - 1 do
  begin
    mTemplate := AServices.CodeObjects[mIndex];
    if (mTemplate <> nil) and ARules.UsesAtlas(ScriptLanguages(mTemplate)) then
    begin
      AIndexes := AIndexes + [mIndex];
      AItems := AItems + [string(mTemplate.Shortcut) + ' – ' + string(mTemplate.Description)];
    end;
  end;
end;

procedure TAtlasIdeTemplateScripts.InsertChosen;
var
  mServices: IOTACodeTemplateServices;
  mView: IOTAEditView;
  mChoice: Integer;
  mIndexes: TArray<Integer>;
  mItems: TArray<string>;
  mAlive: IAtlasRequestAlive;
begin
  if (FRules = nil) or not TemplateServices(mServices) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView = nil then
  begin
    Say(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertNoEditor));
    Exit;
  end;
  CollectAtlasTemplates(mServices, FRules, mIndexes, mItems);
  if Length(mItems) = 0 then
  begin
    Say(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertNone));
    Exit;
  end;
  mChoice := 0;
  mAlive := Alive;
  if not TAtlasChoiceDialog.Execute(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertTitle),
    TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertPrompt), mItems, mChoice) then
  begin
    Exit;
  end;
  // Während des Dialogs abgemeldet: einfügen wie gewählt, aber nichts mehr melden.
  if not mServices.InsertCode(mIndexes[mChoice], mView, False) and mAlive.Alive then
  begin
    Say(TAtlasTemplateUiTexts.Fmt(TAtlasTemplateUiTextId.InsertFailed, [mItems[mChoice]]));
  end;
end;

end.
