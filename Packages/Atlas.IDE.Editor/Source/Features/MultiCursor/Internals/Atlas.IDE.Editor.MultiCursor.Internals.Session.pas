/// <summary>Ablauf mehrerer Einfügemarken (#589) über einen Editorpuffer (IAtlasEditSurface), ohne Open Tools
/// API.</summary>
/// <remarks>
/// Die Sitzung hält Puffer, Text, Marken ([0] = Hauptmarke, also Cursor und Markierung der IDE) und die eigenen
/// Schritte für Rückgängig und Wiederholen. Was sich an den Marken ändert, rechnet
/// Atlas.IDE.Editor.MultiCursor.Internals.Carets aus; hier geht es in den Puffer (ein Schreiber je Schritt, also ein
/// Rückgängig-Schritt).
/// - Vor jedem Schritt liest die Sitzung die Hauptmarke aus dem Puffer und zieht eine Änderung nach, deren Meldung
///   noch aussteht; danach setzt sie die Hauptmarke.
/// - BufferChanged: Steht der Text auf dem Stand vor bzw. nach einem eigenen Schritt (Rückgängig, Wiederholen der
///   IDE), kehren dessen Marken zurück. Eine andere Änderung an der Hauptmarke führt sie an allen Marken aus
///   (Mirror, eigener Schritt), eine Änderung anderswo verschiebt die Marken.
/// - Wechselt die Datei, endet die Sitzung; ebenso, wenn der Puffer beim Schreiben wirft (die Ausnahme geht an den
///   Aufrufer).
/// Tasten, Maus, Takt, Zwischenablage, Statusfeld und Zeichnen bleiben in der IDE
/// (Atlas.IDE.Editor.MultiCursor.Hosting.Editor), die über AOnFinish und AOnRefresh erfährt, wann die Marken enden
/// bzw. neu gezeigt werden. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Internals.Session;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Internals.CaretSteps,
  Atlas.Plugin.Editor.Contract;

type
  TAtlasMultiCursorSession = class(TInterfacedObject, IAtlasMultiCursorSession)
  private
    FOnFinish: TProc;
    FOnRefresh: TProc;
    // Puffer, Text nach dem letzten bekannten Stand, Marken ([0] = Hauptmarke).
    FSurface: IAtlasEditSurface;
    FText: string;
    FLines: TArray<string>;
    FCarets: TAtlasCarets;
    FWriting: Boolean;
    FSteps: TAtlasCaretSteps;
    /// <summary>Hauptmarke aus ASurface lesen und mit den übrigen verschmelzen; unbewegt behält sie ihre
    /// gewünschte Spalte.</summary>
    procedure ReadMain(const ASurface: IAtlasEditSurface);
    /// <summary>Text von ASurface und die Marken mit der Hauptmarke aus dem Puffer; False ohne Puffer oder bei
    /// schreibgeschütztem Puffer.</summary>
    function Prepare(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
    /// <summary>ANewText in den Puffer schreiben, den Schritt merken und ACarets als neue Marken setzen.</summary>
    procedure Apply(const AText, ANewText: string; const ACarets: TAtlasCarets);
    /// <summary>ACarets als Marken zu AText übernehmen und die Hauptmarke in den Puffer schreiben.</summary>
    procedure SetCarets(const AText: string; const ACarets: TAtlasCarets);
    /// <summary>Den Unterschied von AText zu ANewText als eine Ersetzung in den Puffer schreiben.</summary>
    procedure WriteBuffer(const AText, ANewText: string);
    /// <summary>AText als bekannten Stand merken, samt seiner Zeilen.</summary>
    procedure SetText(const AText: string);
    /// <summary>Hauptmarke FCarets[0] in den Puffer.</summary>
    procedure WriteMain;
    /// <summary>Marken an AText anpassen (Rückgängig, Mirror, Shift).</summary>
    procedure Reconcile(const AText: string);
  public
    /// <summary>AOnFinish: Die Zusatzmarken sind zu Ende (Datei gewechselt); AOnRefresh: nach einem Schritt
    /// zeigen.</summary>
    constructor Create(const AOnFinish, AOnRefresh: TProc);
    /// <summary>Hauptmarke aus Cursor und Markierung von ASurface.</summary>
    class function MainOf(const ASurface: IAtlasEditSurface): TAtlasCaret; static;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function ShowsFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    function LineText(ALine: Integer): string;
    /// <inheritdoc/>
    procedure BufferChanged;
    /// <inheritdoc/>
    procedure SyncMain;
    /// <inheritdoc/>
    procedure DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind; const AInsert: string);
    /// <inheritdoc/>
    function DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char; const AChars: string): Boolean;
    /// <inheritdoc/>
    procedure DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove; AExtend: Boolean);
    /// <inheritdoc/>
    function Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
    /// <inheritdoc/>
    procedure DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
    /// <inheritdoc/>
    procedure DoSkip(const ASurface: IAtlasEditSurface);
    /// <inheritdoc/>
    function Next(const ASurface: IAtlasEditSurface): Boolean;
    /// <inheritdoc/>
    function LineEnds(const ASurface: IAtlasEditSurface): Boolean;
    /// <inheritdoc/>
    function Vertical(const ASurface: IAtlasEditSurface; AUp: Boolean): Boolean;
    /// <inheritdoc/>
    function Toggle(const ASurface: IAtlasEditSurface; const AFileName: string; ALine, ACharacter: Integer): Boolean;
    /// <inheritdoc/>
    function Place(const ASurface: IAtlasEditSurface; const ACarets: TAtlasCarets): Boolean;
    /// <inheritdoc/>
    function Surface: IAtlasEditSurface;
    /// <inheritdoc/>
    function Carets: TAtlasCarets;
    /// <inheritdoc/>
    function Writing: Boolean;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Editor.MultiCursor.Internals.Carets,
  Atlas.Plugin.Editor.LineMove,
  Atlas.IDE.Editor.MultiCursor.Internals.CaretRanges,
  Atlas.IDE.Editor.MultiCursor.Internals.Wrap;

{ TAtlasMultiCursorSession }

constructor TAtlasMultiCursorSession.Create(const AOnFinish, AOnRefresh: TProc);
begin
  inherited Create;
  FOnFinish := AOnFinish;
  FOnRefresh := AOnRefresh;
end;

class function TAtlasMultiCursorSession.MainOf(const ASurface: IAtlasEditSurface): TAtlasCaret;
var
  mAnchorLine, mAnchorCharacter, mLine, mCharacter: Integer;
begin
  ASurface.ReadSelection(mAnchorLine, mAnchorCharacter, mLine, mCharacter);
  if (mAnchorLine = mLine) and (mAnchorCharacter = mCharacter) then
  begin
    Result := TAtlasCaret.At(mLine, mCharacter);
  end
  else
  begin
    Result := TAtlasCaret.Range(mAnchorLine, mAnchorCharacter, mLine, mCharacter);
  end;
end;

procedure TAtlasMultiCursorSession.ReadMain(const ASurface: IAtlasEditSurface);
var
  mMain: TAtlasCaret;
begin
  mMain := MainOf(ASurface);
  // Steht sie noch, wo der letzte Schritt sie gesetzt hat, gilt auch ihre gewünschte Spalte für ↑/↓ weiter.
  if (mMain.Line = FCarets[0].Line) and (mMain.Character = FCarets[0].Character) and
    (mMain.AnchorLine = FCarets[0].AnchorLine) and (mMain.AnchorCharacter = FCarets[0].AnchorCharacter) then
  begin
    mMain.Column := FCarets[0].Column;
  end;
  FCarets[0] := mMain;
  FCarets := TAtlasMultiCursor.Merge(FCarets);
end;

function TAtlasMultiCursorSession.Prepare(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
begin
  Result := False;
  AText := '';
  if (ASurface = nil) or ASurface.IsReadOnly then
  begin
    Exit;
  end;
  if Active and not ShowsFile(ASurface.FileName) then
  begin
    Finish;
  end;
  AText := ASurface.Text;
  // Eine Änderung, deren Meldung noch aussteht, zuerst nachziehen.
  if Active and (AText <> FText) then
  begin
    Reconcile(AText);
    AText := FText;
  end;
  if Active then
  begin
    ReadMain(ASurface);
  end
  else
  begin
    FCarets := [MainOf(ASurface)];
    SetText(AText);
  end;
  FSurface := ASurface;
  Result := True;
end;

procedure TAtlasMultiCursorSession.Apply(const AText, ANewText: string; const ACarets: TAtlasCarets);
begin
  WriteBuffer(AText, ANewText);
  FSteps.Add(AText, ANewText, FCarets, ACarets);
  SetCarets(ANewText, ACarets);
end;

procedure TAtlasMultiCursorSession.SetCarets(const AText: string; const ACarets: TAtlasCarets);
begin
  FCarets := Copy(ACarets);
  SetText(AText);
  if Length(FCarets) > 0 then
  begin
    WriteMain;
  end;
  FOnRefresh();
end;

procedure TAtlasMultiCursorSession.WriteBuffer(const AText, ANewText: string);
var
  mStart, mOldLength: Integer;
  mInsert: string;
  mEdits: TAtlasTextEdits;
begin
  if not TAtlasLineMover.Difference(AText, ANewText, mStart, mOldLength, mInsert) then
  begin
    Exit;
  end;
  // Eine Ersetzung: ein Rückgängig-Schritt für alle Marken.
  mEdits := nil;
  SetLength(mEdits, 1);
  mEdits[0] := TAtlasTextEdit.Create(mStart, mOldLength, mInsert);
  FWriting := True;
  try
    FSurface.Write(AText, mEdits);
  except
    // Was im Puffer steht, ist unbekannt: Die Marken passen nicht mehr sicher.
    FWriting := False;
    Finish;
    raise;
  end;
  FWriting := False;
end;

procedure TAtlasMultiCursorSession.SetText(const AText: string);
begin
  FText := AText;
  FLines := TAtlasMultiCursor.Lines(AText);
end;

procedure TAtlasMultiCursorSession.WriteMain;
begin
  FSurface.WriteSelection(FCarets[0].AnchorLine, FCarets[0].AnchorCharacter, FCarets[0].Line,
    FCarets[0].Character);
end;

function TAtlasMultiCursorSession.Active: Boolean;
begin
  Result := Length(FCarets) > 1;
end;

function TAtlasMultiCursorSession.Count: Integer;
begin
  Result := Length(FCarets);
end;

function TAtlasMultiCursorSession.Surface: IAtlasEditSurface;
begin
  Result := FSurface;
end;

function TAtlasMultiCursorSession.Carets: TAtlasCarets;
begin
  Result := FCarets;
end;

function TAtlasMultiCursorSession.Writing: Boolean;
begin
  Result := FWriting;
end;

function TAtlasMultiCursorSession.ShowsFile(const AFileName: string): Boolean;
begin
  Result := (FSurface <> nil) and TPathKeys.Same(AFileName, FSurface.FileName);
end;

procedure TAtlasMultiCursorSession.Finish;
var
  mWas: Boolean;
begin
  mWas := Active;
  FCarets := nil;
  FSteps.Clear;
  FSurface := nil;
  FText := '';
  FLines := nil;
  if mWas then
  begin
    FOnFinish();
  end;
end;

function TAtlasMultiCursorSession.LineText(ALine: Integer): string;
begin
  Result := '';
  if (ALine >= 0) and (ALine < Length(FLines)) then
  begin
    Result := FLines[ALine];
  end;
end;

procedure TAtlasMultiCursorSession.BufferChanged;
begin
  if Active and not FWriting then
  begin
    Reconcile(FSurface.Text);
  end;
end;

procedure TAtlasMultiCursorSession.Reconcile(const AText: string);
var
  mMirrored: string;
  mCarets: TAtlasCarets;
begin
  if not Active or (AText = FText) then
  begin
    Exit;
  end;
  // Rückgängig bzw. Wiederholen eines eigenen Schritts: dessen Marken.
  if FSteps.Recall(AText, mCarets) then
  begin
    FCarets := mCarets;
    SetText(AText);
    Exit;
  end;
  // Fremde Änderung: an der Hauptmarke an allen Marken ausführen, sonst die Marken verschieben.
  FSteps.Clear;
  if TAtlasMultiCursor.Mirror(FText, AText, FCarets, mMirrored, mCarets) then
  begin
    WriteBuffer(AText, mMirrored);
    SetText(mMirrored);
    FCarets := mCarets;
    WriteMain;
  end
  else
  begin
    FCarets := TAtlasMultiCursor.Shift(FText, AText, FCarets);
    SetText(AText);
  end;
end;

procedure TAtlasMultiCursorSession.SyncMain;
begin
  if not Active then
  begin
    Exit;
  end;
  ReadMain(FSurface);
end;

procedure TAtlasMultiCursorSession.DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind;
  const AInsert: string);
var
  mText, mNewText: string;
  mCarets: TAtlasCarets;
begin
  if Prepare(ASurface, mText) and TAtlasMultiCursor.Edit(mText, FCarets, AKind, AInsert, mNewText, mCarets) then
  begin
    Apply(mText, mNewText, mCarets);
  end;
end;

function TAtlasMultiCursorSession.DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char;
  const AChars: string): Boolean;
var
  mText: string;
  mWrapped: TAtlasWrapResult;
begin
  Result := TAtlasWrapSelection.Accepts(AOpen, AChars) and Prepare(ASurface, mText) and
    TAtlasWrapSelection.Wrap(TAtlasMultiCursor.Lines(mText), TAtlasCaretRanges.RangesOf(FCarets), AOpen, AChars,
    mWrapped);
  if Result then
  begin
    Apply(mText, string.Join(TTextLines.LineBreakOf(mText), mWrapped.Lines),
      TAtlasCaretRanges.CaretsOf(mWrapped.Selections));
  end;
end;

procedure TAtlasMultiCursorSession.DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove;
  AExtend: Boolean);
var
  mText: string;
begin
  if Prepare(ASurface, mText) then
  begin
    SetCarets(mText, TAtlasMultiCursor.Move(FLines, FCarets, AMove, AExtend, ASurface.TabWidth));
  end;
end;

function TAtlasMultiCursorSession.Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
var
  mText: string;
begin
  AText := '';
  Result := Prepare(ASurface, mText);
  if Result then
  begin
    AText := TAtlasMultiCursor.SelectedText(mText, FCarets, TTextLines.LineBreakOf(mText));
    // Ohne Markierung bleibt Kopieren der IDE.
    Result := AText <> '';
  end;
end;

procedure TAtlasMultiCursorSession.DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
var
  mText, mNewText: string;
  mCarets: TAtlasCarets;
begin
  if (AClipboard <> '') and Prepare(ASurface, mText) and TAtlasMultiCursor.Paste(mText, FCarets, AClipboard,
    mNewText, mCarets) then
  begin
    Apply(mText, mNewText, mCarets);
  end;
end;

procedure TAtlasMultiCursorSession.DoSkip(const ASurface: IAtlasEditSurface);
var
  mText: string;
  mCarets: TAtlasCarets;
begin
  if not Prepare(ASurface, mText) or not TAtlasMultiCursor.SkipOccurrence(FLines, FCarets, False, False,
    mCarets) then
  begin
    Exit;
  end;
  SetCarets(mText, mCarets);
  if Length(mCarets) > 0 then
  begin
    ASurface.Reveal(mCarets[High(mCarets)].Line);
  end;
end;

function TAtlasMultiCursorSession.Next(const ASurface: IAtlasEditSurface): Boolean;
var
  mText: string;
  mCarets: TAtlasCarets;
  mWas: Boolean;
begin
  Result := False;
  mWas := Active;
  if not Prepare(ASurface, mText) then
  begin
    Exit;
  end;
  case TAtlasMultiCursor.NextOccurrence(FLines, FCarets, False, False, mCarets) of
    TAtlasOccurrence.WordSelected:
      begin
        FCarets := mCarets;
        WriteMain;
        ASurface.Paint;
        Result := True;
      end;
    TAtlasOccurrence.Added:
      begin
        SetCarets(mText, mCarets);
        ASurface.Reveal(mCarets[High(mCarets)].Line);
        Result := True;
      end;
  else
    // Kein Wort am Cursor: ohne Marken bekommt die IDE die Taste (Quelltext formatieren).
    Result := mWas;
    if not mWas then
    begin
      FCarets := nil;
    end;
  end;
end;

function TAtlasMultiCursorSession.LineEnds(const ASurface: IAtlasEditSurface): Boolean;
var
  mText: string;
begin
  Result := Prepare(ASurface, mText) and FCarets[0].HasSelection;
  if Result then
  begin
    SetCarets(mText, TAtlasMultiCursor.LineEnds(FLines, FCarets[0]));
    ASurface.Paint;
  end;
end;

function TAtlasMultiCursorSession.Vertical(const ASurface: IAtlasEditSurface; AUp: Boolean): Boolean;
var
  mText: string;
  mCarets: TAtlasCarets;
begin
  Result := Prepare(ASurface, mText) and TAtlasMultiCursor.AddVertical(FLines, FCarets, AUp, ASurface.TabWidth,
    mCarets);
  if Result then
  begin
    SetCarets(mText, mCarets);
    ASurface.Reveal(mCarets[High(mCarets)].Line);
  end;
end;

function TAtlasMultiCursorSession.Toggle(const ASurface: IAtlasEditSurface; const AFileName: string; ALine,
  ACharacter: Integer): Boolean;
var
  mText: string;
begin
  Result := Prepare(ASurface, mText) and TPathKeys.Same(AFileName, ASurface.FileName);
  if Result then
  begin
    SetCarets(mText, TAtlasMultiCursor.Toggle(FCarets, ALine, ACharacter));
    ASurface.Paint;
  end;
end;

/// <summary>APos in ALines klemmen: Zeile in den Text, Zeichen höchstens bis zum Zeilenende.</summary>
procedure ClampPos(const ALines: TArray<string>; var ALine, ACharacter: Integer);
begin
  ALine := Max(0, Min(ALine, High(ALines)));
  if Length(ALines) = 0 then
  begin
    ACharacter := 0;
    Exit;
  end;
  ACharacter := Max(0, Min(ACharacter, Length(ALines[ALine])));
end;

function TAtlasMultiCursorSession.Place(const ASurface: IAtlasEditSurface; const ACarets: TAtlasCarets): Boolean;
var
  mText: string;
  mCarets: TAtlasCarets;
  mIndex, mLine: Integer;
begin
  Result := (Length(ACarets) > 0) and Prepare(ASurface, mText);
  if not Result then
  begin
    Exit;
  end;
  mCarets := Copy(ACarets);
  for mIndex := 0 to High(mCarets) do
  begin
    ClampPos(FLines, mCarets[mIndex].Line, mCarets[mIndex].Character);
    ClampPos(FLines, mCarets[mIndex].AnchorLine, mCarets[mIndex].AnchorCharacter);
    mCarets[mIndex].Column := -1;
  end;
  mCarets := TAtlasMultiCursor.Merge(mCarets);
  // Vorher gemerkt: Bleibt nur eine Marke, beendet SetCarets die Sitzung, und FCarets ist leer (#4533).
  mLine := mCarets[0].Line;
  SetCarets(mText, mCarets);
  ASurface.Reveal(mLine);
  ASurface.Paint;
end;

end.
