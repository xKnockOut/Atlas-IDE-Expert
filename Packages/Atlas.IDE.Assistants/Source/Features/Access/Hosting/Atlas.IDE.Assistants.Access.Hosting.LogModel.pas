/// <summary>Ansichtsmodell des Fensters „Atlas-KI-Protokoll“ (#2049) und der Randmarken (#2616), ohne
/// Framework.</summary>
/// <remarks>
/// Texte der Zellen, der Kopfzeile und der Gründe gegen das Zurücknehmen, der Filter je Assistent und die Farbe eines
/// Assistenten (Nummer modulo Zahl der Platzhalterfarben, unbekannte Herkunft gedämpft). Dazu die Auswahl „Alle
/// Assistenten“ ohne Steuerelement und wann die Knöpfe über der Liste frei sind (#3990): Das Fenster
/// (Atlas.IDE.Assistants.Access.Hosting.LogFrame) liest beides nur ab.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LogModel;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.Log;

type
  /// <summary>Texte des Fensters ohne Frame: Zellen, Art, Kopfzeile, Grund gegen Zurücknehmen.</summary>
  TAtlasAssistantsLogTexts = class
  public
    /// <summary>Text der Spalten: Zeit, Art, Assistent, Datei · Stelle, Ergebnis.</summary>
    class function Cells(const AEntry: TAtlasAssistantsLogEntry): TArray<string>; static;
    /// <summary>Beschriftung der Art AKind.</summary>
    class function KindCaption(AKind: TAtlasAssistantsLogKind): string; static;
    /// <summary>Kopfzeile; leer ohne Einträge.</summary>
    class function HeaderText(const ACounts: TAtlasAssistantsLogCounts; ASince: TDateTime): string; static;
    /// <summary>Warum sich ein Eintrag nicht zurücknehmen lässt; '' wenn doch.</summary>
    class function BlockText(ABlock: TAtlasLogRevertBlock): string; static;
  end;

  TAtlasLogFilter = class
  public
    /// <summary>Assistent eines Eintrags (Client und Sitzung).</summary>
    class function OriginOf(const AEntry: TAtlasAssistantsLogEntry): TAtlasAssistantOrigin; static;
    /// <summary>Assistenten von AEntries in der Reihenfolge ihres ersten Eintrags.</summary>
    class function AssistantsIn(const AEntries: TArray<TAtlasAssistantsLogEntry>): TArray<TAtlasAssistantOrigin>;
      static;
    /// <summary>Einträge von AEntries, die von AOrigin stammen (unbekannte Herkunft: die ohne Angaben).</summary>
    class function OfAssistant(const AEntries: TArray<TAtlasAssistantsLogEntry>;
      const AOrigin: TAtlasAssistantOrigin): TArray<TAtlasAssistantsLogEntry>; static;
    /// <summary>Zeile des Eintrags mit der Kennung AId; -1, wenn er nicht dabei ist.</summary>
    class function RowOf(const AEntries: TArray<TAtlasAssistantsLogEntry>; AId: Integer): Integer; static;
  end;

  /// <summary>Auswahl „Alle Assistenten“ oder einer davon über dem KI-Protokoll (#2616), ohne Steuerelement:
  /// hält alle Einträge und liefert die gezeigten. Nummer 0 der Auswahl steht für alle, ab 1 für die Assistenten
  /// in der Reihenfolge ihres ersten Eintrags.</summary>
  TAtlasLogAssistantChoice = record
  private
    FAll: TArray<TAtlasAssistantsLogEntry>;
    FAssistants: TArray<TAtlasAssistantOrigin>;
    FFilter: TAtlasAssistantOrigin;
    FFiltering: Boolean;
  public
    /// <summary>Alle Einträge; der gewählte Assistent bleibt, solange er Einträge hat, sonst wieder alle.</summary>
    procedure SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>);
    /// <summary>Nur Einträge von AOrigin zeigen; mit AOn = False wieder alle.</summary>
    procedure ShowAssistant(const AOrigin: TAtlasAssistantOrigin; AOn: Boolean);
    /// <summary>Wahl über die Nummer der Auswahl; 0 oder eine Nummer außerhalb zeigt alle.</summary>
    procedure Pick(AItemIndex: Integer);
    /// <summary>Gezeigte Einträge (nach dem Filter).</summary>
    function Shown: TArray<TAtlasAssistantsLogEntry>;
    /// <summary>Texte der Auswahl: „Alle Assistenten“, dann je Assistent sein Name.</summary>
    function Captions: TArray<string>;
    /// <summary>Nummer der Auswahl für den gezeigten Stand.</summary>
    function ItemIndex: Integer;
    /// <summary>Mit höchstens einem Assistenten gibt es nichts zu wählen.</summary>
    function CanChoose: Boolean;
    /// <summary>Alle Einträge vor dem Filter.</summary>
    property All: TArray<TAtlasAssistantsLogEntry> read FAll;
  end;

  /// <summary>Wann die Knöpfe über dem KI-Protokoll frei sind.</summary>
  TAtlasLogButtonStates = class
  public
    /// <summary>„Unterschied“: nur für Einträge mit behaltener Änderung.</summary>
    class function DiffEnabled(const AEntry: TAtlasAssistantsLogEntry): Boolean; static;
    /// <summary>Ob das Fenster bei Auswahl von AEntry fragt, ob Zurücknehmen geht (nur Änderungen).</summary>
    class function AsksRevert(const AEntry: TAtlasAssistantsLogEntry): Boolean; static;
    /// <summary>„Zurücknehmen“: nur ohne Sperre.</summary>
    class function RevertEnabled(ABlock: TAtlasLogRevertBlock): Boolean; static;
    /// <summary>„Alle dieser Sitzung“: erst mit einer Änderung.</summary>
    class function SessionEnabled(const ACounts: TAtlasAssistantsLogCounts): Boolean; static;
  end;

  TAtlasAssistantColors = class
  public
    /// <summary>Farbe ab 0 für AIndex bei ACount Farben; -1 (unbekannt) bleibt -1.</summary>
    class function ColorIndex(AIndex, ACount: Integer): Integer; static;
    /// <summary>Farbe des Assistenten AIndex: die Töne der Platzhalter von AColors (deutlich verschieden, gegen
    /// den Grund lesbar), unbekannt gedämpft.</summary>
    class function ColorOf(AIndex: Integer; const AColors: TAtlasColors): TAtlasColor; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

const
  cKindTexts: array[TAtlasAssistantsLogKind] of TAtlasAssistantsViewTextId = (TAtlasAssistantsViewTextId.LogKindEdited,
    TAtlasAssistantsViewTextId.LogKindRefused, TAtlasAssistantsViewTextId.LogKindHeld,
    TAtlasAssistantsViewTextId.LogKindDiscarded,
    TAtlasAssistantsViewTextId.LogKindBuild, TAtlasAssistantsViewTextId.LogKindQuestion,
    TAtlasAssistantsViewTextId.LogKindReverted);

{ TAtlasAssistantsLogTexts }

class function TAtlasAssistantsLogTexts.KindCaption(AKind: TAtlasAssistantsLogKind): string;
begin
  Result := TAtlasAssistantsViewStrings.Text(cKindTexts[AKind]);
end;

class function TAtlasAssistantsLogTexts.Cells(const AEntry: TAtlasAssistantsLogEntry): TArray<string>;
var
  mPlace, mResult: string;
begin
  mPlace := ExtractFileName(AEntry.FileName);
  mResult := AEntry.Detail;
  if AEntry.HasChange then
  begin
    if AEntry.Change.LastLine > AEntry.Change.FirstLine then
    begin
      mPlace := mPlace + ' · ' + TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogLines,
        [AEntry.Change.FirstLine, AEntry.Change.LastLine]);
    end
    else
    begin
      mPlace := mPlace + ' · ' + TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogLine,
        [AEntry.Change.FirstLine]);
    end;
    if AEntry.Method <> '' then
    begin
      mPlace := mPlace + ' · ' + AEntry.Method;
    end;
    mResult := TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogPlusMinus, [AEntry.Change.Added,
      AEntry.Change.Removed]);
  end;
  if AEntry.Reverted then
  begin
    mResult := mResult + ' · ' + KindCaption(TAtlasAssistantsLogKind.Reverted);
  end;
  Result := TArray<string>.Create(FormatDateTime('hh:nn:ss', AEntry.Time, FormatSettings), KindCaption(AEntry.Kind),
    TAtlasAssistantsViewStrings.Display(TAtlasLogFilter.OriginOf(AEntry)), mPlace, mResult);
end;

class function TAtlasAssistantsLogTexts.HeaderText(const ACounts: TAtlasAssistantsLogCounts;
  ASince: TDateTime): string;
begin
  Result := '';
  if ASince <> 0 then
  begin
    Result := TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogHeader,
      [FormatDateTime('hh:nn', ASince, FormatSettings), ACounts.Edits, ACounts.Builds, ACounts.Refused]);
  end;
end;

class function TAtlasAssistantsLogTexts.BlockText(ABlock: TAtlasLogRevertBlock): string;
begin
  case ABlock of
    TAtlasLogRevertBlock.ChangedSince:
      Result := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertChanged);
    TAtlasLogRevertBlock.TooLarge:
      Result := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertTooLarge);
    TAtlasLogRevertBlock.AlreadyReverted:
      Result := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertAlready);
  else
    Result := '';
  end;
end;

{ TAtlasLogFilter }

class function TAtlasLogFilter.OriginOf(const AEntry: TAtlasAssistantsLogEntry): TAtlasAssistantOrigin;
begin
  Result := TAtlasAssistantOrigin.Make(AEntry.Client, AEntry.Session);
end;

class function TAtlasLogFilter.OfAssistant(const AEntries: TArray<TAtlasAssistantsLogEntry>;
  const AOrigin: TAtlasAssistantOrigin): TArray<TAtlasAssistantsLogEntry>;
var
  mEntry: TAtlasAssistantsLogEntry;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AEntries));
  mCount := 0;
  for mEntry in AEntries do
  begin
    if OriginOf(mEntry).SameAs(AOrigin) then
    begin
      Result[mCount] := mEntry;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLogFilter.RowOf(const AEntries: TArray<TAtlasAssistantsLogEntry>; AId: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AEntries) do
  begin
    if AEntries[mIndex].Id = AId then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

class function TAtlasLogFilter.AssistantsIn(
  const AEntries: TArray<TAtlasAssistantsLogEntry>): TArray<TAtlasAssistantOrigin>;
var
  mEntry: TAtlasAssistantsLogEntry;
  mOrigin, mSeen: TAtlasAssistantOrigin;
  mFound: Boolean;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    mOrigin := OriginOf(mEntry);
    mFound := False;
    for mSeen in Result do
    begin
      if mSeen.SameAs(mOrigin) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [mOrigin];
    end;
  end;
end;

{ TAtlasLogAssistantChoice }

procedure TAtlasLogAssistantChoice.SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>);
begin
  FAll := AEntries;
  FAssistants := TAtlasLogFilter.AssistantsIn(FAll);
  if FFiltering and (Length(TAtlasLogFilter.OfAssistant(FAll, FFilter)) = 0) then
  begin
    // Der gewählte Assistent hat keine Einträge mehr (Leeren): wieder alle.
    FFiltering := False;
  end;
end;

procedure TAtlasLogAssistantChoice.ShowAssistant(const AOrigin: TAtlasAssistantOrigin; AOn: Boolean);
begin
  FFilter := AOrigin;
  FFiltering := AOn;
end;

procedure TAtlasLogAssistantChoice.Pick(AItemIndex: Integer);
var
  mIndex: Integer;
begin
  mIndex := AItemIndex - 1;
  if (mIndex >= 0) and (mIndex <= High(FAssistants)) then
  begin
    ShowAssistant(FAssistants[mIndex], True);
  end
  else
  begin
    ShowAssistant(Default(TAtlasAssistantOrigin), False);
  end;
end;

function TAtlasLogAssistantChoice.Shown: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := FAll;
  if FFiltering then
  begin
    Result := TAtlasLogFilter.OfAssistant(FAll, FFilter);
  end;
end;

function TAtlasLogAssistantChoice.Captions: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FAssistants) + 1);
  Result[0] := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogFilterAll);
  for mIndex := 0 to High(FAssistants) do
  begin
    Result[mIndex + 1] := TAtlasAssistantsViewStrings.Assistant(FAssistants[mIndex]);
  end;
end;

function TAtlasLogAssistantChoice.ItemIndex: Integer;
var
  mIndex: Integer;
begin
  if FFiltering then
  begin
    for mIndex := 0 to High(FAssistants) do
    begin
      if FAssistants[mIndex].SameAs(FFilter) then
      begin
        Exit(mIndex + 1);
      end;
    end;
  end;
  Result := 0;
end;

function TAtlasLogAssistantChoice.CanChoose: Boolean;
begin
  Result := Length(FAssistants) > 1;
end;

{ TAtlasLogButtonStates }

class function TAtlasLogButtonStates.DiffEnabled(const AEntry: TAtlasAssistantsLogEntry): Boolean;
begin
  Result := AEntry.HasChange and AEntry.Change.Kept;
end;

class function TAtlasLogButtonStates.AsksRevert(const AEntry: TAtlasAssistantsLogEntry): Boolean;
begin
  Result := AEntry.Kind = TAtlasAssistantsLogKind.Edited;
end;

class function TAtlasLogButtonStates.RevertEnabled(ABlock: TAtlasLogRevertBlock): Boolean;
begin
  Result := ABlock = TAtlasLogRevertBlock.None;
end;

class function TAtlasLogButtonStates.SessionEnabled(const ACounts: TAtlasAssistantsLogCounts): Boolean;
begin
  Result := ACounts.Edits > 0;
end;

{ TAtlasAssistantColors }

class function TAtlasAssistantColors.ColorIndex(AIndex, ACount: Integer): Integer;
begin
  Result := -1;
  if (AIndex >= 0) and (ACount > 0) then
  begin
    Result := AIndex mod ACount;
  end;
end;

class function TAtlasAssistantColors.ColorOf(AIndex: Integer; const AColors: TAtlasColors): TAtlasColor;
var
  mColor: Integer;
begin
  mColor := ColorIndex(AIndex, Length(AColors.Placeholders));
  if mColor < 0 then
  begin
    Exit(AColors.Muted);
  end;
  Result := AColors.Placeholders[Low(AColors.Placeholders) + mColor];
end;

end.
