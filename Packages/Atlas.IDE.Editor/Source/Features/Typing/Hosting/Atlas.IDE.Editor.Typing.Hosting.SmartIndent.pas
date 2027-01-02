/// <summary>Einrückung beim Tippen im Editor: Puffer, Schreibmarke und die Anfrage an den Server (#1827).</summary>
/// <remarks>
/// Was sich ändert, rechnet der Server (atlas.server.smartIndent, Editing.Internals.SmartIndent); ob die Antwort
/// noch passt, Atlas.IDE.Editor.Typing.Internals.SmartIndent; hier bleiben Puffer, Schreibmarke und die Anfrage.
/// - Den Zeilenumbruch erkennt Atlas.IDE.Editor.Typing.Hosting.EnterWatch, ohne Enter zu
///   binden; dieser Handler läuft nach dem Kommentar fortsetzen (#696) und
///   übernimmt die Zeile nie, damit das Muster fortsetzen (#671) danach läuft.
/// - Die Anfrage läuft im Hintergrund (TAtlasBackgroundRequest), die IDE wartet
///   nicht. Hat sich bis zur Antwort etwas geändert, verfällt sie.
/// - Atlas schreibt die Änderungen als eigenen Schreiber (CreateUndoableWriter)
///   und merkt sie sich (IAtlasIndentUndo): Das erste Strg+Z direkt danach geht
///   über TryUndo an Atlas und nimmt nur die Einrückung zurück, der
///   Zeilenumbruch bleibt; das zweite nimmt ihn zurück (#3325). Das gilt auch,
///   wenn die IDE beides zu einem Schritt zusammenlegt.
/// - Shift+Enter (#3327): Atlas fragt nicht, die IDE rückt wie ohne Atlas ein.
/// - begin getippt (#3322): EditorModified sieht eine Zeile mit nur begin und
///   der Schreibmarke dahinter und fragt im Modus "begin"; der Server rückt es
///   auf die Spalte von if/else/for/while/with, außer die Datei rückt solche
///   begin sonst ein.
/// - Schalter: smartIndent.* in den globalen Einstellungen, ausgewertet vom
///   Server; ist alles aus, antwortet er mit null.
/// - ColumnAt fragt für das Einfügen (#1832, editor.smartPaste) die Spalte der
///   Einfügezeile; dort wartet der Hauptthread kurz.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.SmartIndent;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Typing.Contract.SmartIndent,
  Atlas.IDE.Editor.Typing.Contract.IndentUndo,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch;

type
  /// <summary>Rückt nach Enter und nach „begin“ ein, mit eigener Rücknahme.</summary>
  TAtlasIdeSmartIndent = class
  private
    FWatch: TAtlasEnterWatch;
    /// <summary>Gilt, solange das Objekt lebt; eine eingereihte Prüfung auf "begin" fragt es.</summary>
    FAlive: IAtlasRequestAlive;
    FRequest: TAtlasBackgroundRequest;
    /// <summary>Eigene Anfrage für "begin getippt": Ein Enter direkt danach wartet nicht auf sie.</summary>
    FTypedRequest: TAtlasBackgroundRequest;
    FSessionOf: TFunc<TLspSession>;
    FBusy: TFunc<Boolean>;
    FRules: IAtlasSmartIndentRules;
    FUndo: IAtlasIndentUndo;
    /// <summary>Schreibmarke vor der Einrückung; Strg+Z setzt sie zurück, wenn Atlas selbst schreibt.</summary>
    FUndoCursor: TOTAEditPos;
    /// <summary>Laufende Sitzung; nil ohne Anmeldung oder Server.</summary>
    function Session: TLspSession;
    /// <summary>Keine eigene Anfrage läuft und der Aufrufer meldet nichts Laufendes (ABusy von Create).</summary>
    function Idle: Boolean;
    /// <summary>Stand der Zeile ALine (0-basiert) in AView.</summary>
    class function AskedOf(const AView: IOTAEditView; ALine: Integer): TAtlasSmartIndentAsked; static;
    /// <summary>Nach Enter; False: Atlas übernimmt die Zeile nicht.</summary>
    function Run(const AView: IOTAEditView): Boolean;
    /// <summary>Antwort nach Enter: anwenden, wenn Ansicht, Zeile und Schreibmarke noch passen.</summary>
    procedure Answered(const AView: IOTAEditView; const AAsked: TAtlasSmartIndentAsked;
      const AAnswer: TAtlasSmartIndentAnswer);
    /// <summary>Fragt den Server mit AArguments im Hintergrund; die Antwort geht an TypedAnswered (ATyped, eigene
    /// Anfrage) bzw. Answered.</summary>
    procedure Ask(const ASession: TLspSession; const AArguments: string; const AView: IOTAEditView;
      const AAsked: TAtlasSmartIndentAsked; ATyped: Boolean);
    /// <summary>Änderungen und Schreibmarke von AAnswer in AView.</summary>
    procedure Apply(const AView: IOTAEditView; const AAnswer: TAtlasSmartIndentAnswer);
    /// <summary>Nach einer Änderung: begin eben getippt (#3322)?</summary>
    procedure CheckTypedBegin(const AView: IOTAEditView);
    /// <summary>Antwort nach "begin getippt": anwenden, wenn die Zeile noch so getippt ist.</summary>
    procedure TypedAnswered(const AView: IOTAEditView; const AAsked: TAtlasSmartIndentAsked;
      const AAnswer: TAtlasSmartIndentAnswer);
  public
    /// <summary>Meldet den Handler bei AWatch an, das länger lebt. ASessionOf liefert die Sitzung oder nil; ABusy:
    /// Vervollständigung oder Platzhalter offen; ARules liest Anfragen und Antworten; AUndo merkt die Einrückung für
    /// Strg+Z.</summary>
    constructor Create(AWatch: TAtlasEnterWatch; const ASessionOf: TFunc<TLspSession>; const ABusy: TFunc<Boolean>;
      const ARules: IAtlasSmartIndentRules; const AUndo: IAtlasIndentUndo);
    /// <summary>Meldet den Handler ab, wartet die laufenden Anfragen ab und vergisst die Rücknahme der
    /// Einrückung.</summary>
    destructor Destroy; override;
    /// <summary>Strg+Z direkt nach der Einrückung (#3325): True, wenn Atlas nur die Einrückung zurückgenommen hat;
    /// False gibt die Taste an die IDE.</summary>
    function TryUndo: Boolean;
    /// <summary>Aus EditorViewModified: Steht in der Zeile der Schreibmarke nur begin, fragt Atlas danach, ob es
    /// zurückrückt (#3322).</summary>
    procedure EditorModified(const AView: IOTAEditView);
    /// <summary>EditorModified für die Befehle des Moduls (Ansicht als IInterface, sonst nichts).</summary>
    procedure ViewModified(const AView: IInterface);
    /// <summary>Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Spalte einer Anweisung am Anfang der Zeile ALine (0-basiert) von ABuffer mit Text AText; False
    /// ohne Server, ohne Antwort oder bei abgeschaltetem smartIndent.</summary>
    function ColumnAt(const ABuffer: IOTAEditBuffer; const AText: string; ALine: Integer;
      out AColumn: Integer): Boolean;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Plugin.Editor.EditSurface;

const
  cHandlerName = 'SmartIndent';
  /// <summary>Spalte beim Einfügen: kurz, sonst bleibt die bisherige Heuristik.</summary>
  cColumnTimeoutMs = 500;

/// <summary>Schreibt AEdits (aufsteigend, ohne Überlappung) als einen Rückgängig-Schritt in ABuffer mit Text
/// AText.</summary>
procedure WriteEdits(const ABuffer: IOTAEditBuffer; const AText: string; const AEdits: TArray<TLspTextEdit>);
var
  mEdits: TAtlasTextEdits;
  mIndex, mStart: Integer;
begin
  mEdits := nil;
  SetLength(mEdits, Length(AEdits));
  for mIndex := 0 to High(AEdits) do
  begin
    mStart := TAtlasEditorBuffer.CharOffset(AText, AEdits[mIndex].StartPos.Line, AEdits[mIndex].StartPos.Character);
    mEdits[mIndex] := TAtlasTextEdit.Create(mStart,
      TAtlasEditorBuffer.CharOffset(AText, AEdits[mIndex].EndPos.Line, AEdits[mIndex].EndPos.Character) - mStart,
      AEdits[mIndex].NewText);
  end;
  TAtlasEditorSnapshots.WriteEdits(ABuffer, AText, mEdits);
end;

type
  /// <summary>Puffer einer Ansicht als IAtlasIndentUndoSurface (#3325).</summary>
  TIndentUndoSurface = class(TInterfacedObject, IAtlasIndentUndoSurface)
  private
    FView: IOTAEditView;
    FCursor: TOTAEditPos;
  public
    constructor Create(const AView: IOTAEditView; const ACursor: TOTAEditPos);
    function Text: string;
    function Step(ARedo: Boolean): Boolean;
    procedure Replace(const AOld, ANew: string);
  end;

{ TIndentUndoSurface }

constructor TIndentUndoSurface.Create(const AView: IOTAEditView; const ACursor: TOTAEditPos);
begin
  inherited Create;
  FView := AView;
  FCursor := ACursor;
end;

function TIndentUndoSurface.Text: string;
begin
  Result := TAtlasEditorBuffer.Text(FView.Buffer);
end;

function TIndentUndoSurface.Step(ARedo: Boolean): Boolean;
begin
  if ARedo then
  begin
    Result := FView.Buffer.Redo;
  end
  else
  begin
    Result := FView.Buffer.Undo;
  end;
end;

procedure TIndentUndoSurface.Replace(const AOld, ANew: string);
begin
  // Die IDE hat Einrückung und Zeilenumbruch zusammengelegt: Atlas schreibt den Stand nach dem Umbruch selbst.
  TAtlasEditorSnapshots.WriteDifference(FView.Buffer, AOld, ANew);
  FView.CursorPos := FCursor;
end;

{ TAtlasIdeSmartIndent }

function TAtlasIdeSmartIndent.Session: TLspSession;
begin
  Result := nil;
  if FRules <> nil then
  begin
    Result := TLspSession.From(FSessionOf);
  end;
end;

function TAtlasIdeSmartIndent.Idle: Boolean;
begin
  Result := not FRequest.Busy and not (Assigned(FBusy) and FBusy());
end;

class function TAtlasIdeSmartIndent.AskedOf(const AView: IOTAEditView; ALine: Integer): TAtlasSmartIndentAsked;
begin
  Result := TAtlasSmartIndentAsked.Create(AView.Buffer.FileName, ALine, TAtlasEditorBuffer.LineText(AView, ALine + 1),
    TAtlasEditorBuffer.LineText(AView, ALine));
end;

function TAtlasIdeSmartIndent.Run(const AView: IOTAEditView): Boolean;
var
  mSession: TLspSession;
  mAsked: TAtlasSmartIndentAsked;
begin
  Result := False;
  mSession := Session;
  // Shift+Enter: ohne Einrückung durch Atlas (#3327).
  if (mSession = nil) or FWatch.Shifted or not Idle or AView.Buffer.IsReadOnly or
    not FRules.IsSource(AView.Buffer.FileName) then
  begin
    Exit;
  end;
  mAsked := AskedOf(AView, AView.CursorPos.Line - 1);
  if not FRules.Applies(mAsked.PreviousText) then
  begin
    Exit;
  end;
  Ask(mSession, FRules.Arguments(TLspSession.PathToUri(mAsked.FileName), mAsked.Line,
    TAtlasEditorBuffer.BlockIndent(AView.Buffer), True, False), AView, mAsked, False);
end;

procedure TAtlasIdeSmartIndent.Ask(const ASession: TLspSession; const AArguments: string;
  const AView: IOTAEditView; const AAsked: TAtlasSmartIndentAsked; ATyped: Boolean);
var
  mSession: TLspSession;
  mArguments: string;
  mAsked: TAtlasSmartIndentAsked;
  mAnswer: TAtlasSmartIndentAnswer;
  mView: IOTAEditView;
  mRequest: TAtlasBackgroundRequest;
  mRules: IAtlasSmartIndentRules;
begin
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  ASession.Sync(AAsked.FileName, TAtlasEditorBuffer.Text(AView.Buffer));
  mSession := ASession;
  mArguments := AArguments;
  mAsked := AAsked;
  mView := AView;
  mAnswer := Default(TAtlasSmartIndentAnswer);
  mRules := FRules;
  mRequest := FRequest;
  if ATyped then
  begin
    mRequest := FTypedRequest;
  end;
  mRequest.Start(
    mSession.Use.Guarded(
      procedure
      var
        mValue: TJSONValue;
      begin
        mValue := mSession.RunCommand(cAtlasSmartIndentCommand, mArguments, cAtlasSmartIndentTimeoutMs);
        try
          mRules.ReadAnswer(mValue, mAnswer);
        finally
          mValue.Free;
        end;
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      if AOk and ATyped then
      begin
        TypedAnswered(mView, mAsked, mAnswer);
      end
      else if AOk then
      begin
        Answered(mView, mAsked, mAnswer);
      end;
    end);
end;

procedure TAtlasIdeSmartIndent.Apply(const AView: IOTAEditView; const AAnswer: TAtlasSmartIndentAnswer);
var
  mCursor: TOTAEditPos;
  mBefore: string;
begin
  if Length(AAnswer.Edits) > 0 then
  begin
    mBefore := TAtlasEditorBuffer.Text(AView.Buffer);
    FUndoCursor := AView.CursorPos;
    WriteEdits(AView.Buffer, mBefore, AAnswer.Edits);
    if FUndo <> nil then
    begin
      FUndo.Remember(AView.Buffer.FileName, mBefore, TAtlasEditorBuffer.Text(AView.Buffer));
    end;
  end;
  mCursor.Line := AAnswer.Cursor.Line + 1;
  mCursor.Col := TLspSession.IndexToColumn(TAtlasEditorBuffer.LineText(AView, mCursor.Line), AAnswer.Cursor.Character,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  AView.CursorPos := mCursor;
  AView.MoveViewToCursor;
  AView.Paint;
end;

procedure TAtlasIdeSmartIndent.Answered(const AView: IOTAEditView; const AAsked: TAtlasSmartIndentAsked;
  const AAnswer: TAtlasSmartIndentAnswer);
var
  mNow: TAtlasSmartIndentAsked;
  mCursor: TOTAEditPos;
  mTabWidth: Integer;
begin
  if (FRules = nil) or (AView = nil) or (AView.Buffer = nil) or (AView <> TAtlasEditorBuffer.ActiveView) or
    (AAnswer.Cursor.Line <> AAsked.Line) then
  begin
    Exit;
  end;
  mNow := AskedOf(AView, AAsked.Line);
  mTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  mCursor := AView.CursorPos;
  if FRules.StillValid(AAsked, mNow, mCursor.Line - 1,
    TLspSession.ColumnToIndex(mNow.LineText, mCursor.Col, mTabWidth)) then
  begin
    Apply(AView, AAnswer);
  end;
end;

procedure TAtlasIdeSmartIndent.ViewModified(const AView: IInterface);
begin
  TAtlasEditorBuffer.WithView(AView, EditorModified);
end;

procedure TAtlasIdeSmartIndent.EditorModified(const AView: IOTAEditView);
var
  mView: IOTAEditView;
  mAlive: IAtlasRequestAlive;
begin
  // Billige Vorprüfung im Notifier; der Rest erst, wenn die IDE die Schreibmarke gesetzt hat.
  if (AView = nil) or (AView.Buffer = nil) or not Enabled or
    not SameText(Trim(TAtlasEditorBuffer.LineText(AView, AView.CursorPos.Line)), 'begin') then
  begin
    Exit;
  end;
  mView := AView;
  mAlive := FAlive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.SmartIndent,
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.SmartIndent,
        procedure
        begin
          CheckTypedBegin(mView);
        end);
    end);
end;

procedure TAtlasIdeSmartIndent.CheckTypedBegin(const AView: IOTAEditView);
var
  mSession: TLspSession;
  mAsked: TAtlasSmartIndentAsked;
  mCursor: TOTAEditPos;
begin
  mSession := Session;
  if FTypedRequest.Busy or (mSession = nil) or not Idle then
  begin
    Exit;
  end;
  if (AView <> TAtlasEditorBuffer.ActiveView) or (AView.Buffer = nil) or AView.Buffer.IsReadOnly or
    not FRules.IsSource(AView.Buffer.FileName) then
  begin
    Exit;
  end;
  mCursor := AView.CursorPos;
  if mCursor.Line < 2 then
  begin
    Exit;
  end;
  mAsked := AskedOf(AView, mCursor.Line - 1);
  if not FRules.TypedBegin(mAsked.LineText, TLspSession.ColumnToIndex(mAsked.LineText, mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer))) then
  begin
    Exit;
  end;
  Ask(mSession, FRules.Arguments(TLspSession.PathToUri(mAsked.FileName), mAsked.Line,
    TAtlasEditorBuffer.BlockIndent(AView.Buffer), True, cAtlasSmartIndentBeginMode), AView, mAsked, True);
end;

procedure TAtlasIdeSmartIndent.TypedAnswered(const AView: IOTAEditView; const AAsked: TAtlasSmartIndentAsked;
  const AAnswer: TAtlasSmartIndentAnswer);
var
  mNow: TAtlasSmartIndentAsked;
  mCursor: TOTAEditPos;
begin
  if (FRules = nil) or (AView = nil) or (AView.Buffer = nil) or (AView <> TAtlasEditorBuffer.ActiveView) or
    (AAnswer.Cursor.Line <> AAsked.Line) then
  begin
    Exit;
  end;
  mNow := AskedOf(AView, AAsked.Line);
  mCursor := AView.CursorPos;
  if FRules.StillTyped(AAsked, mNow, mCursor.Line - 1, TLspSession.ColumnToIndex(mNow.LineText,
    mCursor.Col, TAtlasEditorBuffer.TabWidth(AView.Buffer))) then
  begin
    Apply(AView, AAnswer);
  end;
end;

constructor TAtlasIdeSmartIndent.Create(AWatch: TAtlasEnterWatch; const ASessionOf: TFunc<TLspSession>;
  const ABusy: TFunc<Boolean>; const ARules: IAtlasSmartIndentRules; const AUndo: IAtlasIndentUndo);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FWatch := AWatch;
  FSessionOf := ASessionOf;
  FBusy := ABusy;
  FRules := ARules;
  FUndo := AUndo;
  FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.SmartIndent);
  FTypedRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.SmartIndent);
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

destructor TAtlasIdeSmartIndent.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  if FWatch <> nil then
  begin
    FWatch.Remove(cHandlerName);
  end;
  // Wartet die laufende Anfrage ab und verwirft ihre Antwort.
  FreeAndNil(FRequest);
  FreeAndNil(FTypedRequest);
  if FUndo <> nil then
  begin
    FUndo.Forget;
  end;
  inherited;
end;

function TAtlasIdeSmartIndent.TryUndo: Boolean;
var
  mView: IOTAEditView;
  mSurface: IAtlasIndentUndoSurface;
begin
  Result := False;
  if (FUndo = nil) or (Assigned(FBusy) and FBusy()) or TAtlasEditorBuffer.FormEditorInFront then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or mView.Buffer.IsReadOnly or not FUndo.Pending(mView.Buffer.FileName) then
  begin
    Exit;
  end;
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben würde nie freigegeben.
  mSurface := TIndentUndoSurface.Create(mView, FUndoCursor);
  Result := FUndo.Undo(mView.Buffer.FileName, mSurface);
  if Result then
  begin
    mView.MoveViewToCursor;
    mView.Paint;
  end;
end;

class function TAtlasIdeSmartIndent.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled;
end;

function TAtlasIdeSmartIndent.ColumnAt(const ABuffer: IOTAEditBuffer; const AText: string; ALine: Integer;
  out AColumn: Integer): Boolean;
var
  mSession: TLspSession;
  mValue: TJSONValue;
begin
  AColumn := 0;
  mSession := Session;
  Result := (mSession <> nil) and Enabled and FRules.IsSource(ABuffer.FileName);
  if not Result then
  begin
    Exit;
  end;
  mSession.Sync(ABuffer.FileName, AText);
  try
    mValue := mSession.RunCommand(cAtlasSmartIndentCommand, FRules.Arguments(
      TLspSession.PathToUri(ABuffer.FileName), ALine, TAtlasEditorBuffer.BlockIndent(ABuffer), True, True),
      cColumnTimeoutMs);
  except
    on E: ELspClientError do
    begin
      // Beim Einfügen keine Meldung; die bisherige Heuristik gilt.
      TAtlasGuard.Log('smartIndent: ' + TAtlasGuard.MessageText(E.Message));
      Exit(False);
    end;
  end;
  try
    Result := FRules.ReadColumn(mValue, AColumn);
  finally
    mValue.Free;
  end;
end;

end.
