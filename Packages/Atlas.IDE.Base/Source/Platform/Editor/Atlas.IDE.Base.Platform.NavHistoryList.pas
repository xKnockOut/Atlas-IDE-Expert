/// <summary>Navigationsverlauf über Dateien hinweg ohne VCL und Open Tools API: Stapel für Zurück, Vor und
/// Bearbeitungen.</summary>
/// <remarks>
/// Navigationsverlauf über Dateien hinweg (#504), Teil ohne VCL und Open Tools
/// API:
///   - Sprung: andere Datei oder mehr als JumpLines Zeilen (wie VS Code). Die
///     Ausgangsstelle kommt auf den Zurück-Stapel, der Vor-Stapel leert sich.
///   - Zurück/Vor wie im Browser: die aktuelle Stelle wandert auf den anderen
///     Stapel.
///   - Bearbeitungsstellen: eigener Verlauf; eine Änderung höchstens
///     EditMergeLines Zeilen neben der letzten in derselben Datei ersetzt diese.
///     „Letzte Bearbeitungsstelle“ geht bei jedem Aufruf eine weiter zurück,
///     eine neue Änderung beginnt wieder vorn.
///   - Zeilen einfügen oder löschen verschiebt alle Einträge der Datei unterhalb
///     der Stelle; Einträge in gelöschten Zeilen rücken an die Stelle.
///   - Höchstens MaxEntries Einträge je Verlauf, nur für die laufende Sitzung.
/// Zeilen und Spalten 1-basiert wie im Editor.</remarks>
unit Atlas.IDE.Base.Platform.NavHistoryList;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TAtlasNavPlace = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    /// <summary>Text der Zeile (gekürzt) beim Merken.</summary>
    Excerpt: string;
    Time: TDateTime;
    /// <summary>Stelle in AFileName an ALine, AColumn.</summary>
    class function Create(const AFileName: string; ALine, AColumn: Integer): TAtlasNavPlace; static;
    /// <summary>True, wenn AOther in derselben Datei und Zeile liegt.</summary>
    function SameLine(const AOther: TAtlasNavPlace): Boolean;
  end;

{$SCOPEDENUMS ON}
  TAtlasNavKind = (Back, Ahead, Edit);
{$SCOPEDENUMS OFF}

  TAtlasNavListEntry = record
    Kind: TAtlasNavKind;
    /// <summary>Index im jeweiligen Verlauf (für Jump).</summary>
    Index: Integer;
    Place: TAtlasNavPlace;
  end;

  TAtlasNavHistory = class
  public const
    cMaxEntries = 100;
    cJumpLines = 10;
    cEditMergeLines = 3;
    cMaxExcerpt = 80;
  private
    FBack: TList<TAtlasNavPlace>;
    FForward: TList<TAtlasNavPlace>;
    FEdits: TList<TAtlasNavPlace>;
    /// <summary>Wie weit „Letzte Bearbeitungsstelle“ zurückgegangen ist; -1 = noch nicht.</summary>
    FEditCursor: Integer;
    /// <summary>Legt APlace auf AList; liegt oben schon dieselbe Zeile, ersetzt APlace sie.</summary>
    class procedure Push(AList: TList<TAtlasNavPlace>; const APlace: TAtlasNavPlace); static;
    /// <summary>Verschiebt die Stellen in AFileName hinter AAnchor um ADelta Zeilen.</summary>
    class procedure ShiftList(AList: TList<TAtlasNavPlace>; const AFileName: string; AAnchor, ADelta: Integer);
      static;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ist der Weg von AFrom nach ATo ein Sprung?</summary>
    class function IsJump(const AFrom, ATo: TAtlasNavPlace): Boolean; static;
    /// <summary>Auszug für die Liste: getrimmt, Tabs als Leerzeichen, höchstens MaxExcerpt Zeichen.</summary>
    class function Excerpt(const ALineText: string): string; static;
    /// <summary>Der Cursor ist von AFrom nach ATo gesprungen (IsJump prüft der Aufrufer oder hier: ohne Sprung
    /// geschieht nichts).</summary>
    procedure Jumped(const AFrom, ATo: TAtlasNavPlace);
    /// <summary>Ziel für „Zurück“ von ACurrent aus; False ohne Verlauf.</summary>
    function StepBack(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
    /// <summary>Ziel für „Vor“; False ohne Verlauf.</summary>
    function StepForward(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
    /// <summary>An APlace wurde geändert.</summary>
    procedure Edited(const APlace: TAtlasNavPlace);
    /// <summary>Ziel für „Letzte Bearbeitungsstelle“: zuerst die jüngste Änderung, die nicht an ACurrent liegt,
    /// bei weiteren Aufrufen die davor (zuletzt bleibt es bei der ältesten). False ohne Änderung.</summary>
    function LastEdit(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
    /// <summary>In AFileName wurden ab Zeile AAnchor ADelta Zeilen eingefügt (&gt; 0) bzw. gelöscht (&lt; 0):
    /// Einträge unterhalb verschieben sich.</summary>
    procedure LinesChanged(const AFileName: string; AAnchor, ADelta: Integer);
    /// <summary>Einträge für die Liste: Vor-Stapel (fernster zuerst), Zurück-Stapel (jüngster zuerst), dann die
    /// Bearbeitungsstellen (jüngste zuerst).</summary>
    function Entries: TArray<TAtlasNavListEntry>;
    /// <summary>Zu einem Eintrag aus Entries springen: der Verlauf wird bis dorthin zurück- bzw. vorgespult.
    /// Bearbeitungsstellen zählen als neuer Sprung.</summary>
    function Jump(const AEntry: TAtlasNavListEntry; const ACurrent: TAtlasNavPlace;
      out ATarget: TAtlasNavPlace): Boolean;
    /// <summary>Zahl der Stellen für Zurück.</summary>
    function BackCount: Integer;
    /// <summary>Zahl der Stellen für Vor.</summary>
    function ForwardCount: Integer;
    /// <summary>Zahl der gemerkten Bearbeitungsstellen.</summary>
    function EditCount: Integer;
    /// <summary>Leert alle Stapel.</summary>
    procedure Clear;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasNavPlace }

class function TAtlasNavPlace.Create(const AFileName: string; ALine, AColumn: Integer): TAtlasNavPlace;
begin
  Result := Default(TAtlasNavPlace);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := AColumn;
end;

function TAtlasNavPlace.SameLine(const AOther: TAtlasNavPlace): Boolean;
begin
  Result := (Line = AOther.Line) and TPathKeys.Same(FileName, AOther.FileName);
end;

{ TAtlasNavHistory }

constructor TAtlasNavHistory.Create;
begin
  inherited Create;
  FBack := TList<TAtlasNavPlace>.Create;
  FForward := TList<TAtlasNavPlace>.Create;
  FEdits := TList<TAtlasNavPlace>.Create;
  FEditCursor := -1;
end;

destructor TAtlasNavHistory.Destroy;
begin
  FEdits.Free;
  FForward.Free;
  FBack.Free;
  inherited;
end;

class procedure TAtlasNavHistory.Push(AList: TList<TAtlasNavPlace>; const APlace: TAtlasNavPlace);
begin
  if (AList.Count > 0) and AList.Last.SameLine(APlace) then
  begin
    AList[AList.Count - 1] := APlace;
  end
  else
  begin
    AList.Add(APlace);
  end;
  while AList.Count > cMaxEntries do
  begin
    AList.Delete(0);
  end;
end;

class procedure TAtlasNavHistory.ShiftList(AList: TList<TAtlasNavPlace>; const AFileName: string;
  AAnchor, ADelta: Integer);
var
  mIndex: Integer;
  mPlace: TAtlasNavPlace;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mPlace := AList[mIndex];
    if not TPathKeys.Same(mPlace.FileName, AFileName) or (mPlace.Line <= AAnchor) then
    begin
      Continue;
    end;
    if (ADelta < 0) and (mPlace.Line <= AAnchor - ADelta) then
    begin
      // In den gelöschten Zeilen: an die Stelle der Löschung.
      mPlace.Line := AAnchor;
    end
    else
    begin
      mPlace.Line := mPlace.Line + ADelta;
    end;
    AList[mIndex] := mPlace;
  end;
end;

class function TAtlasNavHistory.IsJump(const AFrom, ATo: TAtlasNavPlace): Boolean;
begin
  if (AFrom.FileName = '') or (ATo.FileName = '') then
  begin
    Exit(False);
  end;
  Result := not TPathKeys.Same(AFrom.FileName, ATo.FileName) or (Abs(ATo.Line - AFrom.Line) > cJumpLines);
end;

class function TAtlasNavHistory.Excerpt(const ALineText: string): string;
begin
  Result := Trim(ALineText.Replace(#9, ' '));
  if Length(Result) > cMaxExcerpt then
  begin
    Result := Copy(Result, 1, cMaxExcerpt - 1) + '…';
  end;
end;

procedure TAtlasNavHistory.Jumped(const AFrom, ATo: TAtlasNavPlace);
begin
  if not IsJump(AFrom, ATo) then
  begin
    Exit;
  end;
  Push(FBack, AFrom);
  FForward.Clear;
end;

function TAtlasNavHistory.StepBack(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
begin
  Result := FBack.Count > 0;
  if not Result then
  begin
    Exit;
  end;
  ATarget := FBack.Last;
  FBack.Delete(FBack.Count - 1);
  if ACurrent.FileName <> '' then
  begin
    Push(FForward, ACurrent);
  end;
end;

function TAtlasNavHistory.StepForward(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
begin
  Result := FForward.Count > 0;
  if not Result then
  begin
    Exit;
  end;
  ATarget := FForward.Last;
  FForward.Delete(FForward.Count - 1);
  if ACurrent.FileName <> '' then
  begin
    Push(FBack, ACurrent);
  end;
end;

procedure TAtlasNavHistory.Edited(const APlace: TAtlasNavPlace);
begin
  FEditCursor := -1;
  if (FEdits.Count > 0) and TPathKeys.Same(FEdits.Last.FileName, APlace.FileName) and
    (Abs(FEdits.Last.Line - APlace.Line) <= cEditMergeLines) then
  begin
    FEdits[FEdits.Count - 1] := APlace;
    Exit;
  end;
  FEdits.Add(APlace);
  while FEdits.Count > cMaxEntries do
  begin
    FEdits.Delete(0);
  end;
end;

function TAtlasNavHistory.LastEdit(const ACurrent: TAtlasNavPlace; out ATarget: TAtlasNavPlace): Boolean;
var
  mIndex: Integer;
begin
  Result := FEdits.Count > 0;
  if not Result then
  begin
    Exit;
  end;
  if FEditCursor < 0 then
  begin
    // Erster Aufruf: die jüngste Änderung, außer der Cursor steht schon dort.
    mIndex := FEdits.Count - 1;
    if FEdits[mIndex].SameLine(ACurrent) and (mIndex > 0) then
    begin
      Dec(mIndex);
    end;
  end
  else
  begin
    mIndex := Max(0, FEditCursor - 1);
  end;
  FEditCursor := mIndex;
  ATarget := FEdits[mIndex];
end;

procedure TAtlasNavHistory.LinesChanged(const AFileName: string; AAnchor, ADelta: Integer);
begin
  if ADelta = 0 then
  begin
    Exit;
  end;
  ShiftList(FBack, AFileName, AAnchor, ADelta);
  ShiftList(FForward, AFileName, AAnchor, ADelta);
  ShiftList(FEdits, AFileName, AAnchor, ADelta);
end;

function TAtlasNavHistory.Entries: TArray<TAtlasNavListEntry>;
var
  mIndex: Integer;
  mEntry: TAtlasNavListEntry;
begin
  Result := nil;
  for mIndex := 0 to FForward.Count - 1 do
  begin
    mEntry.Kind := TAtlasNavKind.Ahead;
    mEntry.Index := mIndex;
    mEntry.Place := FForward[mIndex];
    Result := Result + [mEntry];
  end;
  for mIndex := FBack.Count - 1 downto 0 do
  begin
    mEntry.Kind := TAtlasNavKind.Back;
    mEntry.Index := mIndex;
    mEntry.Place := FBack[mIndex];
    Result := Result + [mEntry];
  end;
  for mIndex := FEdits.Count - 1 downto 0 do
  begin
    mEntry.Kind := TAtlasNavKind.Edit;
    mEntry.Index := mIndex;
    mEntry.Place := FEdits[mIndex];
    Result := Result + [mEntry];
  end;
end;

function TAtlasNavHistory.Jump(const AEntry: TAtlasNavListEntry; const ACurrent: TAtlasNavPlace;
  out ATarget: TAtlasNavPlace): Boolean;
var
  mCurrent, mNext: TAtlasNavPlace;
  mCount: Integer;
begin
  mCurrent := ACurrent;
  mCount := FEdits.Count;
  if AEntry.Kind = TAtlasNavKind.Back then
  begin
    mCount := FBack.Count;
  end
  else if AEntry.Kind = TAtlasNavKind.Ahead then
  begin
    mCount := FForward.Count;
  end;
  Result := (AEntry.Index >= 0) and (AEntry.Index < mCount);
  if Result then
  begin
    case AEntry.Kind of
      TAtlasNavKind.Back:
        begin
          // Zurückspulen: alles über dem Eintrag wandert auf den Vor-Stapel.
          while (FBack.Count > AEntry.Index + 1) and StepBack(mCurrent, mNext) do
          begin
            mCurrent := mNext;
          end;
          Result := StepBack(mCurrent, ATarget);
        end;
      TAtlasNavKind.Ahead:
        begin
          while (FForward.Count > AEntry.Index + 1) and StepForward(mCurrent, mNext) do
          begin
            mCurrent := mNext;
          end;
          Result := StepForward(mCurrent, ATarget);
        end;
      TAtlasNavKind.Edit:
        begin
          ATarget := FEdits[AEntry.Index];
          Jumped(ACurrent, ATarget);
        end;
    end;
  end;
end;

function TAtlasNavHistory.BackCount: Integer;
begin
  Result := FBack.Count;
end;

function TAtlasNavHistory.ForwardCount: Integer;
begin
  Result := FForward.Count;
end;

function TAtlasNavHistory.EditCount: Integer;
begin
  Result := FEdits.Count;
end;

procedure TAtlasNavHistory.Clear;
begin
  FBack.Clear;
  FForward.Clear;
  FEdits.Clear;
  FEditCursor := -1;
end;

end.
