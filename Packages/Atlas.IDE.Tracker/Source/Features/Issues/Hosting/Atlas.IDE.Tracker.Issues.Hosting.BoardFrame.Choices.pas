/// <summary>Entscheidungen des Fensters „Atlas-Board“ ohne Fenster: Drücken und Loslassen der Maus, Hinweise,
/// Auswahlen, Statuszeile und Kontextmenü.</summary>
/// <remarks>Der Frame (Hosting.BoardFrame) nimmt Maus und Eingaben entgegen, fragt hier und zeigt die Antwort (#4382).
/// Welche Karten zu sehen sind und wohin sie dürfen, entscheidet weiter das Feature über IAtlasBoardRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.Choices;

interface

uses
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout;

type
{$SCOPEDENUMS ON}
  /// <summary>Folge des Loslassens: Karte verschieben, nach dem Tag filtern oder die Karte öffnen.</summary>
  TAtlasBoardReleaseKind = (None, Move, Tag, Open);
  /// <summary>Einträge des Kontextmenüs einer Karte, von oben nach unten.</summary>
  TAtlasBoardMenuCommand = (Start, Review, Preview, Browse, Copy, Assign);
{$SCOPEDENUMS OFF}

  /// <summary>Was ein Druck neben den Karten auf- oder zuklappt.</summary>
  TAtlasBoardFold = record
    /// <summary>Spalte (nur schmal); cNoColumn = keine.</summary>
    Column: Integer;
    /// <summary>Ist eine Swimlane getroffen? Der Schlüssel der Zeile ohne Wert ist leer.</summary>
    HasLane: Boolean;
    /// <summary>Schlüssel der Swimlane.</summary>
    Lane: string;
    /// <summary>Kopfzeile bzw. Name der Swimlane unter APoint; auf der Karte ACard (-1 = keine) nichts.</summary>
    class function At(const ALayout: TAtlasBoardLayout; const APoint: TPoint; ACard: Integer): TAtlasBoardFold; static;
    /// <summary>Klappt in AFolds um; False, wenn nichts getroffen ist.</summary>
    function Toggle(AFolds: TAtlasBoardFolds): Boolean;
  end;

  /// <summary>Loslassen der linken Maustaste nach einem Druck auf eine Karte.</summary>
  TAtlasBoardRelease = record
    /// <summary>Gedrückte Karte; -1 = keine.</summary>
    Card: Integer;
    /// <summary>Die Karte wurde gezogen.</summary>
    Dragging: Boolean;
    /// <summary>Die Karte ist gesperrt, der Versuch gemeldet: Das Loslassen ist kein Klick.</summary>
    Refused: Boolean;
    /// <summary>Karte unter der Maus beim Loslassen; -1 = keine.</summary>
    Under: Integer;
    /// <summary>Tag unter der Maus beim Drücken; '' neben den Chips.</summary>
    Pressed: string;
    /// <summary>Tag unter der Maus beim Loslassen; '' neben den Chips.</summary>
    Released: string;
    /// <summary>Gilt das Loslassen als Klick auf die Karte?</summary>
    function IsClick: Boolean;
    /// <summary>Galt der Klick einem Chip? Ein Doppelklick beginnt und öffnet dann nichts.</summary>
    function TagClicked: Boolean;
    /// <summary>Folge: Gezogenes wird verschoben, wenn ACanMove; dasselbe Tag filtert, keines öffnet, verschiedene tun
    /// nichts.</summary>
    function Outcome(ACanMove: Boolean): TAtlasBoardReleaseKind;
  end;

  /// <summary>Kleine Entscheidungen zu Maus und Tooltip.</summary>
  TAtlasBoardPointer = record
  public const
    /// <summary>So weit (Pixel bei 96 dpi) muss die Maus wandern, bis aus einem Klick ein Ziehen wird.</summary>
    cDragDistance = 5;
  public
    /// <summary>Ist die Maus von APress bis APoint weiter als ADistance gewandert (waagerecht oder senkrecht)?
    /// </summary>
    class function Lifted(const APress, APoint: TPoint; ADistance: Integer): Boolean; static;
    /// <summary>Teil der Karte ABounds um APoint ohne den Kreis APerson: Darüber zählt ein anderer Hinweis.</summary>
    class function WithoutPerson(const ABounds, APerson: TRect; const APoint: TPoint): TRect; static;
    /// <summary>Tooltip über einer Karte: auf dem Chip ATag dessen Hinweis AHint, sonst der Grund AReason ihrer Sperre
    /// und darunter AHint (ihre Tags, wenn nicht alle zu sehen sind); '' ohne beides.</summary>
    class function CardHint(const ATag, AHint, AReason: string): string; static;
  end;

  /// <summary>Auswahl in der Kopfleiste: Namen und je Eintrag die Kennung.</summary>
  TAtlasBoardPick = record
    /// <summary>Einträge.</summary>
    Names: TArray<string>;
    /// <summary>Kennung je Eintrag.</summary>
    Ids: TArray<string>;
    /// <summary>Gewählter Eintrag; -1 = keiner.</summary>
    Selected: Integer;
    /// <summary>Wird die Auswahl gezeigt?</summary>
    Shown: Boolean;
    /// <summary>Boards aus ASnapshot; gezeigt nur bei mehreren.</summary>
    class function Boards(const ASnapshot: TAtlasBoardSnapshot): TAtlasBoardPick; static;
    /// <summary>Sprints aus ASnapshot; der gezeigte Sprint steht auch dabei, wenn der Tracker ihn nicht mehr nennt.
    /// </summary>
    class function Sprints(const ASnapshot: TAtlasBoardSnapshot): TAtlasBoardPick; static;
    /// <summary>Nimmt den Eintrag AName mit der Kennung AId auf und wählt ihn, wenn es ASelected ist.</summary>
    procedure Add(const AName, AId, ASelected: string);
    /// <summary>Kennung AId des Eintrags AIndex; False ohne solchen Eintrag.</summary>
    function IdAt(AIndex: Integer; out AId: string): Boolean;
  end;

  /// <summary>Text der Statuszeile: der der Steuerung, nach dem Versuch an einer gesperrten Karte (#2437) deren Grund,
  /// solange er gilt.</summary>
  TAtlasBoardStatusText = record
    /// <summary>Text der Steuerung.</summary>
    Text: string;
    /// <summary>Gezeigter Grund einer Sperre; '' = Text ist zu sehen.</summary>
    Reason: string;
    /// <summary>Gezeigter Text; '' = keine Zeile.</summary>
    function Shown: string;
    /// <summary>Neuer Text AText der Steuerung; er löst den Grund ab.</summary>
    procedure Show(const AText: string);
    /// <summary>Grund AReason einer Sperre zeigen; False ohne ('' = frei).</summary>
    function Refuse(const AReason: string): Boolean;
    /// <summary>Neue Sperren ALocks: Gilt der gezeigte Grund für keine Karte mehr, entfällt er.</summary>
    procedure LocksChanged(const ALocks: TArray<TAtlasBoardCardLock>);
  end;

  /// <summary>Kontextmenü einer Karte.</summary>
  TAtlasBoardMenuText = record
    /// <summary>Beschriftung des Eintrags ACommand ohne Sperre.</summary>
    class function Caption(ACommand: TAtlasBoardMenuCommand): string; static;
    /// <summary>Grund aus ALock, der den Eintrag ACommand sperrt; '' = frei.</summary>
    class function Lock(ACommand: TAtlasBoardMenuCommand; const ALock: TAtlasBoardCardLock): string; static;
  end;

  /// <summary>Texte zum gezeigten Stand.</summary>
  TAtlasBoardText = record
    /// <summary>Name der Spalte AColumn von ASnapshot; ohne solche „Ohne Spalte“, bei GitHub ohne Projekt die Zustände
    /// des Issues in der Sprache der Oberfläche.</summary>
    class function ColumnCaption(const ASnapshot: TAtlasBoardSnapshot; AColumn: Integer): string; static;
    /// <summary>Hinweis unter einem Board ohne sichtbare Karten: „Nur meine“ (AOnlyMine) kann welche verbergen.
    /// </summary>
    class function EmptyText(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasBoardFold }

class function TAtlasBoardFold.At(const ALayout: TAtlasBoardLayout; const APoint: TPoint; ACard: Integer):
  TAtlasBoardFold;
var
  mLane: Integer;
begin
  Result.Column := TAtlasBoardLayout.cNoColumn;
  Result.HasLane := False;
  Result.Lane := '';
  if ACard >= 0 then
  begin
    Exit;
  end;
  if ALayout.Narrow then
  begin
    Result.Column := ALayout.HeaderAt(APoint);
  end;
  mLane := ALayout.LaneAt(APoint);
  Result.HasLane := (Result.Column = TAtlasBoardLayout.cNoColumn) and (mLane >= 0);
  if Result.HasLane then
  begin
    Result.Lane := TAtlasBoardLayout.LaneKey(ALayout.Lanes[mLane]);
  end;
end;

function TAtlasBoardFold.Toggle(AFolds: TAtlasBoardFolds): Boolean;
begin
  Result := True;
  if Column <> TAtlasBoardLayout.cNoColumn then
  begin
    AFolds.ToggleColumn(Column);
  end
  else if HasLane then
  begin
    AFolds.ToggleLane(Lane);
  end
  else
  begin
    Result := False;
  end;
end;

{ TAtlasBoardRelease }

function TAtlasBoardRelease.IsClick: Boolean;
begin
  Result := (Card >= 0) and not Refused and not Dragging and (Under = Card);
end;

function TAtlasBoardRelease.TagClicked: Boolean;
begin
  Result := IsClick and ((Pressed <> '') or (Released <> ''));
end;

function TAtlasBoardRelease.Outcome(ACanMove: Boolean): TAtlasBoardReleaseKind;
begin
  Result := TAtlasBoardReleaseKind.None;
  if (Card >= 0) and Dragging and not Refused and ACanMove then
  begin
    Result := TAtlasBoardReleaseKind.Move;
  end
  else if IsClick and (Pressed = Released) then
  begin
    Result := TAtlasBoardReleaseKind.Open;
    if Pressed <> '' then
    begin
      Result := TAtlasBoardReleaseKind.Tag;
    end;
  end;
end;

{ TAtlasBoardPointer }

class function TAtlasBoardPointer.Lifted(const APress, APoint: TPoint; ADistance: Integer): Boolean;
begin
  Result := (Abs(APoint.X - APress.X) > ADistance) or (Abs(APoint.Y - APress.Y) > ADistance);
end;

class function TAtlasBoardPointer.WithoutPerson(const ABounds, APerson: TRect; const APoint: TPoint): TRect;
begin
  Result := ABounds;
  if not APerson.IsEmpty then
  begin
    if APoint.X < APerson.Left then
    begin
      Result.Right := APerson.Left;
    end
    else if APoint.Y >= APerson.Bottom then
    begin
      Result.Top := APerson.Bottom;
    end;
  end;
end;

class function TAtlasBoardPointer.CardHint(const ATag, AHint, AReason: string): string;
begin
  Result := AHint;
  if (ATag = '') and (AReason <> '') then
  begin
    Result := AReason;
    if AHint <> '' then
    begin
      Result := AReason + sLineBreak + AHint;
    end;
  end;
end;

{ TAtlasBoardPick }

class function TAtlasBoardPick.Boards(const ASnapshot: TAtlasBoardSnapshot): TAtlasBoardPick;
var
  mBoard: TAtlasBoardRef;
begin
  Result := Default(TAtlasBoardPick);
  Result.Selected := -1;
  for mBoard in ASnapshot.Boards do
  begin
    Result.Add(mBoard.Name, mBoard.Id, ASnapshot.Board.Id);
  end;
  Result.Shown := Length(Result.Ids) > 1;
end;

class function TAtlasBoardPick.Sprints(const ASnapshot: TAtlasBoardSnapshot): TAtlasBoardPick;
var
  mSprint: TAtlasBoardSprint;
begin
  Result := Default(TAtlasBoardPick);
  Result.Selected := -1;
  for mSprint in ASnapshot.Sprints do
  begin
    Result.Add(mSprint.Name, mSprint.Id, ASnapshot.Sprint.Id);
  end;
  if (Result.Selected < 0) and (ASnapshot.Sprint.Name <> '') then
  begin
    Result.Add(ASnapshot.Sprint.Name, ASnapshot.Sprint.Id, ASnapshot.Sprint.Id);
  end;
  Result.Shown := Length(Result.Ids) > 0;
end;

procedure TAtlasBoardPick.Add(const AName, AId, ASelected: string);
begin
  Names := Names + [AName];
  Ids := Ids + [AId];
  if SameText(AId, ASelected) then
  begin
    Selected := High(Ids);
  end;
end;

function TAtlasBoardPick.IdAt(AIndex: Integer; out AId: string): Boolean;
begin
  AId := '';
  Result := (AIndex >= 0) and (AIndex <= High(Ids));
  if Result then
  begin
    AId := Ids[AIndex];
  end;
end;

{ TAtlasBoardStatusText }

function TAtlasBoardStatusText.Shown: string;
begin
  Result := Reason;
  if Result = '' then
  begin
    Result := Text;
  end;
end;

procedure TAtlasBoardStatusText.Show(const AText: string);
begin
  Text := AText;
  Reason := '';
end;

function TAtlasBoardStatusText.Refuse(const AReason: string): Boolean;
begin
  Result := AReason <> '';
  if Result then
  begin
    Reason := AReason;
  end;
end;

procedure TAtlasBoardStatusText.LocksChanged(const ALocks: TArray<TAtlasBoardCardLock>);
var
  mLock: TAtlasBoardCardLock;
  mValid: Boolean;
begin
  mValid := False;
  for mLock in ALocks do
  begin
    mValid := mValid or (mLock.Change = Reason) or (mLock.Move = Reason) or (mLock.Start = Reason) or
      (mLock.Review = Reason);
  end;
  if not mValid then
  begin
    Reason := '';
  end;
end;

{ TAtlasBoardMenuText }

class function TAtlasBoardMenuText.Caption(ACommand: TAtlasBoardMenuCommand): string;
begin
  case ACommand of
    TAtlasBoardMenuCommand.Start:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuStart);
    TAtlasBoardMenuCommand.Review:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand);
    TAtlasBoardMenuCommand.Preview:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuPreview);
    TAtlasBoardMenuCommand.Browse:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuBrowse);
    TAtlasBoardMenuCommand.Copy:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuCopy);
  else
    Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuAssign);
  end;
end;

class function TAtlasBoardMenuText.Lock(ACommand: TAtlasBoardMenuCommand; const ALock: TAtlasBoardCardLock): string;
begin
  case ACommand of
    TAtlasBoardMenuCommand.Start:
      Result := ALock.Start;
    TAtlasBoardMenuCommand.Review:
      Result := ALock.Review;
    TAtlasBoardMenuCommand.Assign:
      Result := ALock.Change;
  else
    Result := '';
  end;
end;

{ TAtlasBoardText }

class function TAtlasBoardText.ColumnCaption(const ASnapshot: TAtlasBoardSnapshot; AColumn: Integer): string;
begin
  if (AColumn < 0) or (AColumn > High(ASnapshot.Columns)) then
  begin
    Exit(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardNoColumn));
  end;
  Result := ASnapshot.Columns[AColumn].Name;
  if ASnapshot.Kind = TAtlasBoardKind.Repository then
  begin
    Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnOpen);
    if ASnapshot.Columns[AColumn].Resolved then
    begin
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnClosed);
    end;
  end;
end;

class function TAtlasBoardText.EmptyText(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean): string;
begin
  Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardEmpty);
  if AOnlyMine and (Length(ASnapshot.Cards) > 0) then
  begin
    Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardEmptyMine);
  end;
end;

end.
