/// <summary>Code-Vorlagen mit Atlas-Platzhaltern im Editor: Skripte für die Engine „atlas“ und mitgelieferte
/// Vorlagen.</summary>
/// <remarks>
/// Code-Vorlagen mit Atlas-Platzhaltern (#2656) im Editor:
/// - TAtlasIdeTemplateScripts erfüllt IAtlasCodeTemplateScripts für die Engine „atlas“ von Base: Datum, begonnenes
///   Issue (über die Shell aus dem Modul Tracker) und, wenn das Skript sie braucht, Ort der Schreibmarke, Präfixe der
///   Namensregel und Benutzer vom Server (atlas.server.templateContext, kurze Wartezeit). Ohne Server oder Tracker
///   bleiben diese Werte leer; die Vorlage bricht nicht ab. Unbekannte Ausdrücke landen im Protokoll.
/// - Mitgelieferte Vorlagen (atodo, atest, afield): mit editor.templateScripts.builtins als XML in
///   %LOCALAPPDATA%\Atlas\codetemplates und über LoadTemplates geladen; aus nimmt sie wieder heraus
///   (RemoveTemplate). Kopien des Nutzers in seinem Vorlagenordner bleiben, wie sie sind.
/// - „Atlas-Vorlage einfügen …“: Auswahl der geladenen Vorlagen mit Skript „atlas“, eingefügt über InsertCode.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Templates.Hosting.Scripts;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateSessionFunc = reference to function: TLspSession;

  TAtlasIdeTemplateScripts = class(TInterfacedObject, IAtlasCodeTemplateScripts)
  private const
    /// <summary>Die IDE wartet beim Einsetzen der Vorlage: nur kurz auf den Server.</summary>
    cTimeoutMs = 3000;
  private class var
    FInstance: IAtlasCodeTemplateScripts;
    FRules: IAtlasTemplateRules;
    FSession: TAtlasTemplateSessionFunc;
    FIssue: TAtlasTemplateIssueFunc;
    FMessage: TProc<string>;
  private
    /// <summary>Werte für AScript: Platzhalter ACurrent, Datum, begonnenes Issue und, wenn nötig, die Antwort des
    /// Servers.</summary>
    class function Values(const AScript: string;
      const ACurrent: TArray<TAtlasCodeTemplatePoint>): TAtlasTemplateValues; static;
    /// <summary>Unit-Name und die Werte des Servers am Cursor der obersten Ansicht in AValues; ohne Server nur den
    /// Namen.</summary>
    class procedure AskServer(var AValues: TAtlasTemplateValues); static;
    /// <summary>Ordner der mitgelieferten Vorlagen in den lokalen Anwendungsdaten.</summary>
    class function BuiltinFolder: string; static;
    /// <summary>Mitgelieferte Vorlagen in ihren Ordner schreiben und bei der IDE laden.</summary>
    class procedure LoadBuiltins; static;
    /// <summary>Aus dem Ordner geladene Vorlagen aus der IDE nehmen.</summary>
    class procedure RemoveBuiltins; static;
  public
    /// <inheritdoc/>
    function Run(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>):
      TArray<TAtlasCodeTemplatePoint>;
    /// <summary>Anmelden: ARules rechnet, ASession liefert die laufende Sitzung (nil ohne), AIssue das begonnene
    /// Issue, AMessage schreibt eine Zeile in die Meldungsansicht. Legt die mitgelieferten Vorlagen an.</summary>
    class procedure Install(const ARules: IAtlasTemplateRules; const ASession: TAtlasTemplateSessionFunc;
      const AIssue: TAtlasTemplateIssueFunc; const AMessage: TProc<string>); static;
    /// <summary>Abmelden; danach liefert Run nichts mehr.</summary>
    class procedure Uninstall; static;
    /// <summary>Anbieter für die Registry; nil, solange nicht angemeldet.</summary>
    class function Instance: IAtlasCodeTemplateScripts; static;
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
  System.JSON,
  System.Math,
  ToolsAPI,
  CodeTemplateAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Forms.Choice,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Templates.Hosting.Settings,
  Atlas.IDE.Editor.Templates.Hosting.Texts,
  Atlas.Text.AppData;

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

class procedure TAtlasIdeTemplateScripts.Install(const ARules: IAtlasTemplateRules;
  const ASession: TAtlasTemplateSessionFunc; const AIssue: TAtlasTemplateIssueFunc; const AMessage: TProc<string>);
begin
  FRules := ARules;
  FSession := ASession;
  FIssue := AIssue;
  FMessage := AMessage;
  FInstance := TAtlasIdeTemplateScripts.Create;
  ApplySettings;
end;

class procedure TAtlasIdeTemplateScripts.Uninstall;
begin
  FInstance := nil;
  FMessage := nil;
  FIssue := nil;
  FSession := nil;
  FRules := nil;
end;

class function TAtlasIdeTemplateScripts.Instance: IAtlasCodeTemplateScripts;
begin
  Result := FInstance;
end;

class function TAtlasIdeTemplateScripts.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.TemplateScripts;
end;

class procedure TAtlasIdeTemplateScripts.AskServer(var AValues: TAtlasTemplateValues);
var
  mSession: TLspSession;
  mView: IOTAEditView;
  mFileName, mText, mCaretLine: string;
  mLines: TArray<string>;
  mCursor: TOTAEditPos;
  mLine, mCharacter: Integer;
  mAnswer: TJSONValue;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView = nil then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  AValues.UnitName := ChangeFileExt(ExtractFileName(mFileName), '');
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mCursor := mView.CursorPos;
  mLine := mCursor.Line - 1;
  mCaretLine := '';
  if (mLine >= 0) and (mLine < Length(mLines)) then
  begin
    mCaretLine := mLines[mLine];
  end;
  mCharacter := Min(TLspSession.ColumnToIndex(mCaretLine, mCursor.Col, TAtlasEditorBuffer.TabWidth(mView.Buffer)),
    Length(mCaretLine));
  try
    mSession.Sync(mFileName, mText);
    mAnswer := mSession.RunCommand(cAtlasTemplateContextCommand,
      FRules.Arguments(TLspSession.PathToUri(mFileName), mLine, mCharacter), cTimeoutMs);
    try
      FRules.ReadAnswer(mAnswer, AValues);
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      // Ohne Antwort bleiben Ort, Präfixe und Benutzer leer; die Vorlage läuft weiter.
      TAtlasGuard.Log('atlas.server.templateContext: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

class function TAtlasIdeTemplateScripts.Values(const AScript: string;
  const ACurrent: TArray<TAtlasCodeTemplatePoint>): TAtlasTemplateValues;
var
  mKey, mTitle: string;
begin
  Result := Default(TAtlasTemplateValues);
  Result.Points := ACurrent;
  Result.Date := FormatDateTime('yyyy"-"mm"-"dd', System.SysUtils.Date);
  if Assigned(FIssue) and FIssue(mKey, mTitle) then
  begin
    Result.Issue := FRules.IssueKey(mKey);
    Result.IssueTitle := mTitle;
  end;
  if FRules.NeedsServer(AScript) then
  begin
    AskServer(Result);
  end;
end;

function TAtlasIdeTemplateScripts.Run(const AScript: string;
  const ACurrent: TArray<TAtlasCodeTemplatePoint>): TArray<TAtlasCodeTemplatePoint>;
var
  mRun: TAtlasTemplateRun;
  mUnknown: string;
begin
  Result := nil;
  if (FRules = nil) or not Enabled then
  begin
    Exit;
  end;
  mRun := FRules.Run(AScript, Values(AScript, ACurrent));
  for mUnknown in mRun.Unknown do
  begin
    TAtlasGuard.Log('Code-Vorlagen: unbekannter Ausdruck im Skript „atlas“: ' + TAtlasGuard.MessageText(mUnknown));
  end;
  Result := mRun.Points;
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
    if (mTemplate <> nil) and SameText(ExcludeTrailingPathDelimiter(ExtractFileDir(mTemplate.FileName)),
      ExcludeTrailingPathDelimiter(AFolder)) then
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
