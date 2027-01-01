/// <summary>Muster fortsetzen im Editor: Auslöser, Anzeige, Tab und Puffer.</summary>
/// <remarks>
/// Muster fortsetzen (#671) im Editor: Nach Enter am Ende einer Zeile schlägt
/// Atlas die nächste Zeile eines erkannten Musters als Schattentext vor. Was
/// vorgeschlagen wird, rechnet Atlas.IDE.Editor.Typing.Internals.PatternContinuation aus; hier
/// bleiben Auslöser, Anzeige, Tab und Puffer.
/// - Auslöser ist Atlas.IDE.Editor.Typing.Hosting.EnterWatch (nach „Kommentar fortsetzen“).
///   Kein Vorschlag, solange die Vervollständigung offen ist.
/// - Aufzählungswerte: erst aus der Datei selbst, sonst vom Server
///   (atlas.server.enumValues, kurzes Zeitlimit, je Datei und Wert gemerkt).
///   Nummerierte Bezeichner gelten, wenn der neue Name in der Datei vorkommt.
/// - Anzeige über die Vorschau aus Base (IAtlasEditorPreview, Element PatternPreview), nur solange der
///   Cursor in der Zeile steht.
/// - Tab ist nur belegt, solange ein Vorschlag sichtbar ist und der Cursor an
///   seiner Stelle steht: Atlas schreibt die Zeile als einen Rückgängig-Schritt
///   und setzt den Cursor ins erste freie Feld (zwischen leere Hochkommas),
///   sonst ans Zeilenende. Jede andere Änderung und jeder Wechsel der Ansicht
///   verwirft den Vorschlag; das Zeichen wird normal getippt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.PatternContinuation;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.PatternContinuation,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Base.Foundation.EditorPreview;

type
  /// <summary>Schlägt nach Enter die nächste Zeile eines Musters vor.</summary>
  TAtlasIdePatternContinuation = class
  private const
    /// <summary>Höchstens so lange wartet Enter auf die Werte eines Aufzählungstyps vom Server.</summary>
    cEnumTimeoutMs = 100;
    /// <summary>Gemerkte Aufzählungen, danach beginnt der Speicher neu.</summary>
    cMaxCachedEnums = 200;
    /// <summary>Nach der Vervollständigung (0), vor Parameterhilfe und Platzhaltern.</summary>
    cKeyPriority = 5;
  private type
    /// <summary>Tab übernimmt den Vorschlag.</summary>
    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasIdePatternContinuation;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    public
      /// <summary>Taste für AOwner, der sie vor seiner Freigabe abmeldet.</summary>
      constructor Create(AOwner: TAtlasIdePatternContinuation);
    end;
  private
    FWatch: TAtlasEnterWatch;
    FSessionOf: TFunc<TLspSession>;
    FCompletionVisible: TFunc<Boolean>;
    FRules: IAtlasPatternContinuationRules;
    FPreview: IAtlasEditorPreview;
    FKeys: TKeys;
    FEnums: TDictionary<string, TArray<string>>;
    /// <summary>Sichtbarer Vorschlag: Datei, Zeile und Spalte des Cursors (1-basiert), Vorschlag.</summary>
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FSuggestion: TAtlasPatternSuggestion;
    /// <summary>Nach Enter: nächste Zeile eines erkannten Musters als Schattentext zeigen; True, wenn ein Vorschlag
    /// steht.</summary>
    function Run(const AView: IOTAEditView): Boolean;
    /// <summary>Werte des Aufzählungstyps von AMember: zuerst aus AText, dann zwischengespeichert, sonst vom
    /// Server.</summary>
    function EnumValues(const AFileName, AText, AMember: string; ALine, ACharacter: Integer): TArray<string>;
    /// <summary>Steht der Cursor der oberen Ansicht noch dort, wo der Vorschlag gezeigt wird?</summary>
    function AtSuggestion: Boolean;
    /// <summary>Atlas an, Vorschau da, keine Vervollständigung offen und AView beschreibbar?</summary>
    function CanSuggest(const AView: IOTAEditView): Boolean;
    /// <summary>Merkt ASuggestion für den Cursor ACursor in AFileName und zeigt den Schattentext; ACurrent ist die
    /// neue, noch leere Zeile.</summary>
    procedure ShowGhost(const AFileName: string; const ACursor: TOTAEditPos; const ACurrent: string;
      const ASuggestion: TAtlasPatternSuggestion);
    /// <summary>Tab: Vorschlag schreiben, wenn die Schreibmarke noch dort steht; sonst nur verwerfen.</summary>
    procedure Accept;
  public
    /// <summary>Meldet den Handler bei AWatch an, das länger lebt. ASessionOf liefert die Sitzung oder nil;
    /// ACompletionVisible: ist die Vervollständigung offen? ARules erkennt die Muster; APreview zeigt den Vorschlag
    /// (nil: keine Vorschläge).</summary>
    constructor Create(AWatch: TAtlasEnterWatch; const ASessionOf: TFunc<TLspSession>;
      const ACompletionVisible: TFunc<Boolean>; const ARules: IAtlasPatternContinuationRules;
      const APreview: IAtlasEditorPreview);
    /// <summary>Meldet Handler und Tasten ab und verwirft den Vorschlag.</summary>
    destructor Destroy; override;
    /// <summary>editor.continuePattern an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Steht gerade ein Vorschlag?</summary>
    function Visible: Boolean;
    /// <summary>Vorschlag verwerfen.</summary>
    procedure Dismiss;
    /// <summary>Aus EditorViewModified: jede Änderung verwirft einen sichtbaren Vorschlag.</summary>
    procedure EditorModified;
  end;

implementation

uses
  System.JSON,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Text.PathKeys,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.Text.Json,
  Atlas.Text.Lines;

const
  cHandlerName = 'PatternContinuation';

{ TAtlasIdePatternContinuation.TKeys }

constructor TAtlasIdePatternContinuation.TKeys.Create(AOwner: TAtlasIdePatternContinuation);
begin
  inherited Create(cKeyPriority);
  FOwner := AOwner;
end;

function TAtlasIdePatternContinuation.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (AKey = VK_TAB) and (AShift = []) and FOwner.Visible and FOwner.AtSuggestion;
end;

procedure TAtlasIdePatternContinuation.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  TAtlasGuard.Run(TAtlasFeature.ContinueLines,
    procedure
    begin
      FOwner.Accept;
    end);
end;

{ TAtlasIdePatternContinuation }

function TAtlasIdePatternContinuation.EnumValues(const AFileName, AText, AMember: string;
  ALine, ACharacter: Integer): TArray<string>;
var
  mSession: TLspSession;
  mAnswer: TJSONValue;
  mKey: string;
begin
  Result := FRules.LocalEnumValues(AText, AMember);
  if Result <> nil then
  begin
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AFileName) + LowerCase('|' + AMember);
  if FEnums.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mSession := nil;
  if Assigned(FSessionOf) then
  begin
    mSession := FSessionOf();
  end;
  if (mSession = nil) or not mSession.Initialized then
  begin
    Exit;
  end;
  try
    mSession.Sync(AFileName, AText);
    mAnswer := mSession.RunCommand(cAtlasEnumValuesCommand, FRules.EnumArguments(
      TLspSession.PathToUri(AFileName), ALine, ACharacter), cEnumTimeoutMs);
    try
      Result := TJsonRead.Strings(mAnswer);
    finally
      mAnswer.Free;
    end;
  except
    // Zeitlimit oder Fehler: kein Vorschlag für diese Spalte; nicht merken, die nächste Anfrage kann gelingen (#4580).
    on ELspClientError do
      Exit(nil);
  end;
  if FEnums.Count >= cMaxCachedEnums then
  begin
    FEnums.Clear;
  end;
  FEnums.AddOrSetValue(mKey, Result);
end;

function TAtlasIdePatternContinuation.AtSuggestion: Boolean;
begin
  Result := TAtlasEditorBuffer.CursorAt(FFileName, FLine, FColumn);
end;

function TAtlasIdePatternContinuation.CanSuggest(const AView: IOTAEditView): Boolean;
begin
  Result := Enabled and (FRules <> nil) and (AView <> nil) and (AView.Buffer <> nil) and (FPreview <> nil);
  if Result and Assigned(FCompletionVisible) then
  begin
    Result := not FCompletionVisible();
  end;
  Result := Result and not AView.Buffer.IsReadOnly;
end;

procedure TAtlasIdePatternContinuation.ShowGhost(const AFileName: string; const ACursor: TOTAEditPos;
  const ACurrent: string; const ASuggestion: TAtlasPatternSuggestion);
var
  mGhost: string;
begin
  // Schattentext ab dem Cursor: was am Einzug noch fehlt, dann die Zeile.
  mGhost := ASuggestion.Text;
  if ASuggestion.Indent.StartsWith(ACurrent) then
  begin
    mGhost := Copy(ASuggestion.Indent, Length(ACurrent) + 1, MaxInt) + mGhost;
  end;
  FFileName := AFileName;
  FLine := ACursor.Line;
  FColumn := ACursor.Col;
  FSuggestion := ASuggestion;
  TAtlasKeyHook.Add(FKeys);
  FPreview.Show(AFileName, ACursor.Line, ACursor.Col, mGhost);
end;

constructor TAtlasIdePatternContinuation.Create(AWatch: TAtlasEnterWatch; const ASessionOf: TFunc<TLspSession>;
  const ACompletionVisible: TFunc<Boolean>; const ARules: IAtlasPatternContinuationRules;
  const APreview: IAtlasEditorPreview);
begin
  inherited Create;
  FWatch := AWatch;
  FSessionOf := ASessionOf;
  FCompletionVisible := ACompletionVisible;
  FRules := ARules;
  FPreview := APreview;
  FKeys := TKeys.Create(Self);
  FEnums := TDictionary<string, TArray<string>>.Create;
  FWatch.Add(cHandlerName,
    function: Boolean
    begin
      Result := Enabled;
    end,
    function(const AView: IOTAEditView): Boolean
    begin
      Result := Run(AView);
    end);
end;

destructor TAtlasIdePatternContinuation.Destroy;
begin
  if FWatch <> nil then
  begin
    FWatch.Remove(cHandlerName);
  end;
  Dismiss;
  // Vor dem Freigeben abmelden (TAtlasKeyHook).
  if FKeys <> nil then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FreeAndNil(FKeys);
  FreeAndNil(FEnums);
  inherited;
end;

class function TAtlasIdePatternContinuation.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled and TAtlasTypingSettings.Current.ContinuePattern;
end;

function TAtlasIdePatternContinuation.Visible: Boolean;
begin
  Result := FFileName <> '';
end;

/// <summary>Enter am Zeilenende: Zeile ALine (0-basiert) ist leer oder nur eingerückt, und Spalte AColumn steht an
/// ihrem Ende.</summary>
function AtEmptyNewLine(const ALines: TArray<string>; ALine, AColumn, ATabWidth: Integer): Boolean;
begin
  Result := (ALine >= 1) and (ALine <= High(ALines)) and (Trim(ALines[ALine]) = '') and
    (TLspSession.ColumnToIndex(ALines[ALine], AColumn, ATabWidth) >= Length(ALines[ALine]));
end;

/// <summary>Ersetzt Zeile ALine (0-basiert) im Puffer ABuffer (Text AText) durch ANewLine; False, wenn es die Zeile
/// nicht gibt.</summary>
function WriteLine(const ABuffer: IOTAEditBuffer; const AText: string; ALine: Integer; const ANewLine: string):
  Boolean;
var
  mLineBreak: string;
  mLines: TArray<string>;
begin
  mLineBreak := TTextLines.LineBreakOf(AText);
  mLines := AText.Split([#13#10, #10]);
  Result := (ALine >= 0) and (ALine <= High(mLines));
  if not Result then
  begin
    Exit;
  end;
  mLines[ALine] := ANewLine;
  TAtlasEditorSnapshots.WriteDifference(ABuffer, AText, string.Join(mLineBreak, mLines));
end;

function TAtlasIdePatternContinuation.Run(const AView: IOTAEditView): Boolean;
var
  mFileName, mText: string;
  mLines: TArray<string>;
  mCursor: TOTAEditPos;
  mLine: Integer;
  mSuggestion: TAtlasPatternSuggestion;
begin
  Result := False;
  Dismiss;
  if not CanSuggest(AView) then
  begin
    Exit;
  end;
  mFileName := AView.Buffer.FileName;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mLines := mText.Split([#13#10, #10]);
  mCursor := AView.CursorPos;
  mLine := mCursor.Line - 1;
  if not AtEmptyNewLine(mLines, mLine, mCursor.Col, TAtlasEditorBuffer.TabWidth(AView.Buffer)) then
  begin
    Exit;
  end;
  if not FRules.Suggest(mLines, mLine, TAtlasTypingSettings.Current.ContinuePatternMinLines,
    function(const AMember: string; ALine, ACharacter: Integer): TArray<string>
    begin
      Result := EnumValues(mFileName, mText, AMember, ALine, ACharacter);
    end,
    function(const AName: string): Boolean
    begin
      Result := FRules.ContainsWord(mText, AName);
    end, mSuggestion) then
  begin
    Exit;
  end;
  ShowGhost(mFileName, mCursor, mLines[mLine], mSuggestion);
  // Den Zeilenumbruch hat die IDE schon geschrieben; „übernommen“ heißt hier nur: nichts weiter versuchen.
  Result := True;
end;

procedure TAtlasIdePatternContinuation.Accept;
var
  mView: IOTAEditView;
  mBuffer: IOTAEditBuffer;
  mNewLine: string;
  mSuggestion: TAtlasPatternSuggestion;
  mTarget: TOTAEditPos;
  mLine, mCharacter: Integer;
begin
  if not Visible or not AtSuggestion then
  begin
    Dismiss;
    Exit;
  end;
  mSuggestion := FSuggestion;
  mLine := FLine - 1;
  // Erst verwerfen: Das Schreiben ist selbst eine Änderung.
  Dismiss;
  mView := TAtlasEditorBuffer.ActiveView;
  mBuffer := mView.Buffer;
  mNewLine := mSuggestion.Indent + mSuggestion.Text;
  if mBuffer.IsReadOnly or not WriteLine(mBuffer, TAtlasEditorBuffer.Text(mBuffer), mLine, mNewLine) then
  begin
    Exit;
  end;
  mCharacter := Length(mNewLine);
  if Length(mSuggestion.Fields) > 0 then
  begin
    mCharacter := Length(mSuggestion.Indent) + mSuggestion.Fields[0];
  end;
  mTarget.Line := mLine + 1;
  mTarget.Col := TLspSession.IndexToColumn(mNewLine, mCharacter, TAtlasEditorBuffer.TabWidth(mBuffer));
  mView.CursorPos := mTarget;
  mView.MoveViewToCursor;
  mView.Paint;
end;

procedure TAtlasIdePatternContinuation.Dismiss;
begin
  if FFileName = '' then
  begin
    Exit;
  end;
  FFileName := '';
  FSuggestion := Default(TAtlasPatternSuggestion);
  if FKeys <> nil then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  if FPreview <> nil then
  begin
    FPreview.Clear;
  end;
end;

procedure TAtlasIdePatternContinuation.EditorModified;
begin
  Dismiss;
end;

end.
