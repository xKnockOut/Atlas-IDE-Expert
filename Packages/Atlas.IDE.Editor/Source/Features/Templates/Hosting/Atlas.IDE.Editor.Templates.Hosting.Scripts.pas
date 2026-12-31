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
  Atlas.IDE.Editor.Templates.Contract;

type
  /// <summary>Vorlagen der IDE mit Skript „atlas“.</summary>
  TAtlasIdeTemplateScripts = class
  private class var
    FRules: IAtlasTemplateRules;
    FMessage: TProc<string>;
  private
    /// <summary>Ordner der mitgelieferten Vorlagen in den lokalen Anwendungsdaten.</summary>
    class function BuiltinFolder: string; static;
    /// <summary>Mitgelieferte Vorlagen in ihren Ordner schreiben und bei der IDE laden.</summary>
    class procedure LoadBuiltins; static;
    /// <summary>Aus dem Ordner geladene Vorlagen aus der IDE nehmen.</summary>
    class procedure RemoveBuiltins; static;
  public
    /// <summary>Anmelden: ARules rechnet, AMessage schreibt eine Zeile in die Meldungsansicht. Legt die
    /// mitgelieferten Vorlagen an.</summary>
    class procedure Install(const ARules: IAtlasTemplateRules; const AMessage: TProc<string>); static;
    /// <summary>Abmelden; danach tun die Befehle nichts mehr.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.templateScripts an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Mitgelieferte Vorlagen nach editor.templateScripts(.builtins) laden bzw. herausnehmen.</summary>
    class procedure ApplySettings; static;
    /// <summary>„Atlas-Vorlage einfügen …“.</summary>
    class procedure InsertChosen; static;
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

class procedure TAtlasIdeTemplateScripts.Install(const ARules: IAtlasTemplateRules; const AMessage: TProc<string>);
begin
  FRules := ARules;
  FMessage := AMessage;
  ApplySettings;
end;

class procedure TAtlasIdeTemplateScripts.Uninstall;
begin
  FMessage := nil;
  FRules := nil;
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

class procedure TAtlasIdeTemplateScripts.LoadBuiltins;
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

class procedure TAtlasIdeTemplateScripts.ApplySettings;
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

class procedure TAtlasIdeTemplateScripts.InsertChosen;
var
  mServices: IOTACodeTemplateServices;
  mView: IOTAEditView;
  mIndex, mChoice: Integer;
  mTemplate: IOTACodeTemplate;
  mIndexes: TArray<Integer>;
  mItems: TArray<string>;
begin
  if (FRules = nil) or not TemplateServices(mServices) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView = nil then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertNoEditor));
    end;
    Exit;
  end;
  mIndexes := nil;
  mItems := nil;
  for mIndex := 0 to mServices.CodeObjectCount - 1 do
  begin
    mTemplate := mServices.CodeObjects[mIndex];
    if (mTemplate <> nil) and FRules.UsesAtlas(ScriptLanguages(mTemplate)) then
    begin
      mIndexes := mIndexes + [mIndex];
      mItems := mItems + [string(mTemplate.Shortcut) + ' – ' + string(mTemplate.Description)];
    end;
  end;
  if Length(mItems) = 0 then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertNone));
    end;
    Exit;
  end;
  mChoice := 0;
  if not TAtlasChoiceDialog.Execute(TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertTitle),
    TAtlasTemplateUiTexts.Text(TAtlasTemplateUiTextId.InsertPrompt), mItems, mChoice) then
  begin
    Exit;
  end;
  if not mServices.InsertCode(mIndexes[mChoice], mView, False) and Assigned(FMessage) then
  begin
    FMessage(TAtlasTemplateUiTexts.Fmt(TAtlasTemplateUiTextId.InsertFailed, [mItems[mChoice]]));
  end;
end;

end.
