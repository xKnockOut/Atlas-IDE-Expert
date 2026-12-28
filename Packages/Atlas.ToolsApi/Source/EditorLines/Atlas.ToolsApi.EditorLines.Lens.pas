/// <summary>Gemeinsames der Code Lenses im Editor (#66, #189): Abruf je Datei und Textstand beim Server und Platz
/// der Marken hinter dem Zeilenende.</summary>
/// <remarks>
/// Gemeinsames der Code Lenses im Editor (Metriken #66, Testunit #189):
/// - TAtlasLensPoll: Abruf je Datei und Textstand. Ein Zeitgeber fragt nach
///   einer Tipp-Pause den Server (nur, wenn er ohnehin läuft und nicht
///   indexiert, #874), ohne Änderung nur alle RefreshMs neu; scheitert die
///   Anfrage, erst nach RetryMs wieder.
///   Der Befehl läuft im Hintergrund (AskAsync über RunServerCommandAsync des
///   Managers, auf den StopSession wartet); die Antwort kommt über die
///   Nachrichtenschleife. Vorher wartete der Hauptthread bis zum Zeitlimit
///   (im Diagnose-Fenster testUnit und metrics mit zusammen über 50 s).
///   Während eine Antwort aussteht, fragt der Abruf nicht erneut.
/// - TAtlasLensPill: Marke hinter dem Ende einer Zeile (plsEndPaint).
/// - TAtlasLineEndSlot: Platz einer Marke hinter dem Zeilenende. Die IDE ruft
///   die Zeichner einer Zeile nacheinander auf; jede Marke, jeder Fehlertext
///   und jeder Inlay-Hint dort reiht sich über TAtlasLineTail hinter das, was
///   vor ihm in dieser Zeile steht, statt über ihm zu liegen. Wer hinter dem
///   Zeilenende zeichnet, holt seine linke Kante nur hier (Check-WindowHosts,
///   line-end-tail). Paint zeichnet eine Marke nur in der Codefläche
///   (TAtlasEditorCodeClip): Nach waagrechtem Bildlauf läge sie sonst über
///   Zeilennummern und Rinnenspalten.
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.EditorLines.Lens;

interface

uses
  System.Types,
  System.JSON,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.EditorLines.Ask,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Diagnostics.Deadline;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis des Abgleichs vor einer Frage: abgeglichen, kein Server (nicht fragen) oder beschäftigt
  /// (indexiert oder Fehler beim Abgleich; später noch einmal).</summary>
  TAtlasLensSyncResult = (Synced, NoServer, Busy);
{$SCOPEDENUMS OFF}

  /// <summary>Gleicht AText von AFileName mit dem laufenden Server ab (im Hauptthread). Die Basis baut ihn aus
  /// ihrer Sitzung; der Abruf kennt keine Sitzung.</summary>
  TAtlasLensSync = reference to function(const AFileName, AText: string): TAtlasLensSyncResult;

  /// <summary>Befehl mit Argumenten (JSON-Array) im Hintergrund an den laufenden Server (RunServerCommandAsync des
  /// Managers); ADone im Hauptthread mit der Antwort oder nil (kein Server, Fehler, Zeitlimit). Den Wert gibt der
  /// Manager nach ADone frei.</summary>
  TAtlasLensCommandProc = reference to procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<TJSONValue>);

  /// <summary>Serverbefehl eines Abrufs: Name, Argumente (JSON-Array) und Zeitlimit.</summary>
  TAtlasLensRequest = record
    Command: string;
    Arguments: string;
    TimeoutMs: Cardinal;
    /// <summary>Befehl ACommand mit den Argumenten AArguments (JSON-Array als Text) und Zeitlimit in
    /// Millisekunden.</summary>
    class function Create(const ACommand, AArguments: string; ATimeoutMs: Cardinal): TAtlasLensRequest; static;
  end;

  TAtlasLensPoll = record
  public
    /// <summary>Datei und Text im oberen Editor beim letzten Takt.</summary>
    FileName: string;
    Text: string;
    ChangedAt: UInt64;
    /// <summary>Stand der letzten Antwort; '' wenn keiner.</summary>
    FetchedFile: string;
    FetchedText: string;
    FetchedAt: UInt64;
    RetryAt: TAtlasDeadline;
    /// <summary>Ausstehende Frage im Hintergrund.</summary>
    Asked: TAtlasLensAsk;
    /// <summary>Merkt AText von AFileName (oberer Editor); True, wenn er seit AQuietMs still steht, keine Antwort
    /// aussteht, keine Wartezeit offen ist und der Stand noch nicht oder vor mindestens ARefreshMs gefragt wurde.
    /// </summary>
    function Due(const AFileName, AText: string; AQuietMs, ARefreshMs: Cardinal): Boolean;
    /// <summary>Gleicht den gemerkten Text über ASync ab (nil: nicht fragen) und schickt ARequest über ARun in den
    /// Hintergrund. AOnAnswer läuft im Hauptthread, gesichert über AFeature, mit der Antwort oder nil, nur solange
    /// der Abruf weder vergessen (Forget) noch geschlossen (Close) ist; dort Answered aufrufen. False: nicht
    /// gefragt (kein Server; Server indexiert oder Fehler beim Abgleich, dann mit Wartezeit ARetryMs).</summary>
    function AskAsync(const ASync: TAtlasLensSync; const ARun: TAtlasLensCommandProc; AFeature: TAtlasFeature;
      const ARequest: TAtlasLensRequest; ARetryMs: Cardinal; const AOnAnswer: TProc<TJSONValue>): Boolean;
    /// <summary>Antwort von AskAsync eintragen: mit Antwort den gefragten Stand als geholt, ohne (Fehler,
    /// Zeitlimit, kein Server) Wartezeit ARetryMs. True mit Antwort.</summary>
    function Answered(AAnswer: TJSONValue; ARetryMs: Cardinal): Boolean;
    /// <summary>Argumente [uri] bzw. [uri, ALine] für die gemerkte Datei.</summary>
    function UriArguments: string;
    /// <summary>Argumente [uri, ALine] für die gemerkte Datei als JSON-Text; ALine wie vom Befehl erwartet.</summary>
    function UriLineArguments(ALine: Integer): string;
    /// <summary>Gemerkten Stand als gefragt eintragen.</summary>
    procedure Fetched;
    /// <summary>Gefragten Stand vergessen; eine ausstehende Antwort gilt nicht mehr.</summary>
    procedure Forget;
    /// <summary>Ende des Besitzers: Keine ausstehende Antwort erreicht ihn mehr.</summary>
    procedure Close;
  end;

  TAtlasLensPillStyle = record
    Tone: TAtlasColor;
    Back: TAtlasColor;
    /// <summary>Anteil von Tone an Rahmen und Füllung.</summary>
    Border: Double;
    Fill: Double;
    FontStyle: TFontStyles;
    /// <summary>Stil einer Marke: Farbe ATone, Grund ABack; ABorder und AFill sind Anteile von ATone (0 bis 1) an
    /// Rahmen und Füllung.</summary>
    class function Create(ATone, ABack: TAtlasColor; ABorder, AFill: Double; AFontStyle: TFontStyles):
      TAtlasLensPillStyle; static;
  end;

  /// <summary>Platz hinter dem Ende einer gezeichneten Zeile, geteilt mit den anderen Zeichnern dieser Zeile.
  /// </summary>
  TAtlasLineEndSlot = record
  private
    FOwner: Pointer;
    FKey: string;
    FContext: INTACodeEditorPaintContext;
  public
    /// <summary>Linke Kante (Pixel des Editors): drei Zeichen hinter dem Text, mindestens hinter dem, was andere
    /// Zeichner in dieser Zeile schon gesetzt haben.</summary>
    Left: Integer;
    /// <summary>Platz für AOwner in der Zeile ARect von AContext; ALine ist der Text, dessen Ende zählt.</summary>
    class function Take(AOwner: TObject; const AContext: INTACodeEditorPaintContext; const ARect: TRect;
      const ALine: string): TAtlasLineEndSlot; static;
    /// <summary>Zeichnet AText als Marke (TAtlasLensPill) ab Left in der Zeile ARect, beschnitten auf die
    /// Codefläche; Ergebnis: Rechteck der Marke.</summary>
    function Paint(const ARect: TRect; const AText: string; const AStyle: TAtlasLensPillStyle): TRect;
    /// <summary>Gezeichnet bis ARight; der nächste Zeichner der Zeile beginnt dahinter.</summary>
    procedure Done(ARight: Integer);
  end;

  TAtlasLensPill = record
  private
    /// <summary>Zelle drei Zeichen hinter dem Ende von ALine (Text der Zeile in AContext).</summary>
    class function CellAfter(const AContext: INTACodeEditorPaintContext; const ALine: string): TRect; static;
  public
    /// <summary>Nach dem Zeichnen eine Zeile von AFileName mit Zeilenstand und Puffer?</summary>
    class function Ready(AStage: TPaintLineStage; ABeforeEvent: Boolean; const AContext: INTACodeEditorPaintContext;
      const AFileName: string): Boolean; static;
    /// <summary>Zeichnet AText als Marke ab AX in der Zeile ARect; Ergebnis: Rechteck der Marke.</summary>
    class function Paint(ACanvas: TCanvas; const ARect: TRect; AX: Integer; const AText: string;
      const AStyle: TAtlasLensPillStyle): TRect; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Math,
  Winapi.Windows,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Text.Columns,
  Atlas.Text.PathKeys,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.CodeView;

{ TAtlasLensPoll }

function TAtlasLensPoll.Due(const AFileName, AText: string; AQuietMs, ARefreshMs: Cardinal): Boolean;
var
  mMoment: UInt64;
begin
  mMoment := TAtlasTicks.Now;
  Result := TPathKeys.Same(FileName, AFileName) and (Text = AText);
  if not Result then
  begin
    FileName := AFileName;
    Text := AText;
    ChangedAt := mMoment;
    Exit;
  end;
  // Im Designer und auf der Willkommensseite ist der Code nicht zu sehen: keine Anfragen an den Server.
  Result := not Asked.Waiting and (mMoment - ChangedAt >= AQuietMs) and RetryAt.Reached and
    TAtlasIdeCodeView.InFront;
  // Gleicher Stand schon gefragt: nur ab und zu neu.
  if Result and TPathKeys.Same(FetchedFile, FileName) and (FetchedText = Text) then
  begin
    Result := mMoment - FetchedAt >= ARefreshMs;
  end;
end;

{ TAtlasLensRequest }

class function TAtlasLensRequest.Create(const ACommand, AArguments: string; ATimeoutMs: Cardinal): TAtlasLensRequest;
begin
  Result.Command := ACommand;
  Result.Arguments := AArguments;
  Result.TimeoutMs := ATimeoutMs;
end;

{ TAtlasLensPoll }

function TAtlasLensPoll.AskAsync(const ASync: TAtlasLensSync; const ARun: TAtlasLensCommandProc;
  AFeature: TAtlasFeature; const ARequest: TAtlasLensRequest; ARetryMs: Cardinal;
  const AOnAnswer: TProc<TJSONValue>): Boolean;
begin
  Result := False;
  if not Assigned(ASync) or not Assigned(ARun) then
  begin
    Exit;
  end;
  case ASync(FileName, Text) of
    TAtlasLensSyncResult.NoServer:
      Exit;
    TAtlasLensSyncResult.Busy:
      begin
        // Server indexiert (#874), weg oder beschäftigt: später noch einmal, ohne den Editor zu bremsen.
        RetryAt := TAtlasDeadline.After(ARetryMs);
        Exit;
      end;
  end;
  Result := True;
  // Ohne Server ruft ARun den Rückruf sofort; Asked.Waiting ist dann schon wieder aus.
  ARun(ARequest.Command, ARequest.Arguments, ARequest.TimeoutMs, Asked.Start(FileName, Text, AFeature, AOnAnswer));
end;

function TAtlasLensPoll.Answered(AAnswer: TJSONValue; ARetryMs: Cardinal): Boolean;
begin
  Result := Asked.Answered(AAnswer);
  if not Result then
  begin
    // Server beschäftigt, weg oder zu alt (Befehl unbekannt): später noch einmal.
    RetryAt := TAtlasDeadline.After(ARetryMs);
    Exit;
  end;
  FetchedFile := Asked.FileName;
  FetchedText := Asked.Text;
  FetchedAt := TAtlasTicks.Now;
end;

function TAtlasLensPoll.UriArguments: string;
var
  mValues: TJSONArray;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSessionJson.PathToUri(FileName));
    Result := mValues.ToJSON;
  finally
    mValues.Free;
  end;
end;

function TAtlasLensPoll.UriLineArguments(ALine: Integer): string;
var
  mValues: TJSONArray;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSessionJson.PathToUri(FileName));
    mValues.Add(ALine);
    Result := mValues.ToJSON;
  finally
    mValues.Free;
  end;
end;

procedure TAtlasLensPoll.Fetched;
begin
  FetchedFile := FileName;
  FetchedText := Text;
  FetchedAt := TAtlasTicks.Now;
end;

procedure TAtlasLensPoll.Forget;
begin
  FetchedText := '';
  FetchedFile := '';
  Asked.Drop;
end;

procedure TAtlasLensPoll.Close;
begin
  Asked.Close;
end;

{ TAtlasLensPillStyle }

class function TAtlasLensPillStyle.Create(ATone, ABack: TAtlasColor; ABorder, AFill: Double;
  AFontStyle: TFontStyles): TAtlasLensPillStyle;
begin
  Result.Tone := ATone;
  Result.Back := ABack;
  Result.Border := ABorder;
  Result.Fill := AFill;
  Result.FontStyle := AFontStyle;
end;

{ TAtlasLineEndSlot }

class function TAtlasLineEndSlot.Take(AOwner: TObject; const AContext: INTACodeEditorPaintContext;
  const ARect: TRect; const ALine: string): TAtlasLineEndSlot;
begin
  Result.FOwner := AOwner;
  Result.FContext := AContext;
  Result.FKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  Result.Left := TAtlasLineTail.Start(AOwner, Result.FKey, TAtlasLensPill.CellAfter(AContext, ALine).Left);
end;

function TAtlasLineEndSlot.Paint(const ARect: TRect; const AText: string;
  const AStyle: TAtlasLensPillStyle): TRect;
var
  mClip: TAtlasEditorCodeClip;
begin
  mClip := TAtlasEditorCodeClip.Enter(FContext, ARect);
  try
    Result := TAtlasLensPill.Paint(FContext.Canvas, ARect, Left, AText, AStyle);
  finally
    mClip.Leave;
  end;
end;

procedure TAtlasLineEndSlot.Done(ARight: Integer);
begin
  TAtlasLineTail.Finish(FOwner, FKey, ARight);
end;

{ TAtlasLensPill }

class function TAtlasLensPill.Ready(AStage: TPaintLineStage; ABeforeEvent: Boolean;
  const AContext: INTACodeEditorPaintContext; const AFileName: string): Boolean;
begin
  Result := not ABeforeEvent and (AStage = plsEndPaint) and (AContext <> nil) and
    TPathKeys.Same(AContext.FileName, AFileName);
  Result := Result and (AContext.LineState <> nil) and (AContext.EditView <> nil) and
    (AContext.EditView.Buffer <> nil);
end;

class function TAtlasLensPill.CellAfter(const AContext: INTACodeEditorPaintContext; const ALine: string): TRect;
const
  // Abstand der Linse hinter dem Zeilenende in Zeichen
  cGapChars = 3;
var
  mColumn: Integer;
begin
  mColumn := Length(TrimRight(TTextColumns.DisplayLine(ALine,
    TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer)))) + 1;
  Result := AContext.EditorState.GetCharacterPosPx(mColumn + cGapChars, AContext.EditorLineNum);
end;

class function TAtlasLensPill.Paint(ACanvas: TCanvas; const ARect: TRect; AX: Integer; const AText: string;
  const AStyle: TAtlasLensPillStyle): TRect;
const
  cMinFontSize = 6;
  cTextTone = 0.85;
  cCorner = 6;
  cTextPad = 5;
var
  mOldFont: TFont;
  mOldBrush: TBrush;
  mOldPen: TPen;
  mHeight, mTop: Integer;
begin
  mOldFont := TFont.Create;
  try
    mOldFont.Assign(ACanvas.Font);
    mOldBrush := TBrush.Create;
    try
      mOldBrush.Assign(ACanvas.Brush);
      mOldPen := TPen.Create;
      try
        mOldPen.Assign(ACanvas.Pen);
        ACanvas.Font.Size := Max(cMinFontSize, ACanvas.Font.Size - 1);
        ACanvas.Font.Style := AStyle.FontStyle;
        ACanvas.Font.Color := TColor(TAtlasColorMath.Mix(AStyle.Tone, AStyle.Back, cTextTone));
        ACanvas.Pen.Color := TColor(TAtlasColorMath.Mix(AStyle.Tone, AStyle.Back, AStyle.Border));
        ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(AStyle.Tone, AStyle.Back, AStyle.Fill));
        mHeight := ACanvas.TextHeight('Xg');
        mTop := ARect.Top + Max(0, (ARect.Bottom - ARect.Top - mHeight - 2) div 2);
        Result := TRect.Create(AX, mTop, AX + ACanvas.TextWidth(AText) + 10, mTop + mHeight + 2);
        ACanvas.Brush.Style := bsSolid;
        ACanvas.RoundRect(Result.Left, Result.Top, Result.Right, Result.Bottom, cCorner, cCorner);
        ACanvas.Brush.Style := bsClear;
        ACanvas.TextOut(Result.Left + cTextPad, Result.Top + 1, AText);
      finally
        ACanvas.Pen.Assign(mOldPen);
        mOldPen.Free;
      end;
    finally
      ACanvas.Brush.Assign(mOldBrush);
      mOldBrush.Free;
    end;
  finally
    ACanvas.Font.Assign(mOldFont);
    mOldFont.Free;
  end;
end;

end.
