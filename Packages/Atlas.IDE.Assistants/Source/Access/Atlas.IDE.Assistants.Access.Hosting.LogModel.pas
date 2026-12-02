unit Atlas.IDE.Assistants.Access.Hosting.LogModel;

// Ansichtsmodell des Fensters „Atlas-KI-Protokoll“ (#2049) und der Randmarken (#2616), ohne Framework: Texte der
// Zellen, der Kopfzeile und der Gründe gegen das Zurücknehmen, der Filter je Assistent und die Farbe eines
// Assistenten (Nummer modulo Zahl der Platzhalterfarben, unbekannte Herkunft gedämpft).

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.AssistantOrigin,
  Atlas.IDE.Assistants.Access.Contract.Log;

type
  /// <summary>Texte des Fensters ohne Frame: Zellen, Art, Kopfzeile, Grund gegen Zurücknehmen.</summary>
  TAtlasAssistantsLogTexts = class
  public
    /// <summary>Text der Spalten: Zeit, Art, Assistent, Datei · Stelle, Ergebnis.</summary>
    class function Cells(const AEntry: TAtlasAssistantsLogEntry): TArray<string>; static;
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
