/// <summary>Zustand und Texte des Fensters „Atlas-Lokaler Verlauf“ (#4005), ohne VCL.</summary>
/// <remarks>
/// TAtlasLocalHistoryView ist alles, was das Fenster zeigt; der Ablauf (Hosting.Session) füllt es, der Frame zeichnet
/// es. TAtlasLocalHistoryCells macht daraus Zelltexte, Tönung, Statuszeile und Meldungen und sagt, welche Befehle
/// gelten. Zeiten stehen in Ortszeit.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

interface

uses
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
{$SCOPEDENUMS ON}
  /// <summary>Zustand des Fensters.</summary>
  TAtlasLocalHistoryPhase = (
    /// <summary>Die Stände werden zum ersten Mal gelesen.</summary>
    Loading,
    /// <summary>Die Stände sind da.</summary>
    Ready,
    /// <summary>Der Verlauf ist abgeschaltet.</summary>
    Off,
    /// <summary>Kein gespeichertes Projekt offen.</summary>
    NoFolder);

  /// <summary>Tönung einer Zelle; die Farben kommen vom Thema.</summary>
  TAtlasLocalHistoryTone = (Normal, Good, Warning, Bad, Muted);
{$SCOPEDENUMS OFF}

  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasLocalHistoryView = record
    /// <summary>Zustand.</summary>
    Phase: TAtlasLocalHistoryPhase;
    /// <summary>Ordner des Verlaufs; '' ohne.</summary>
    Root: string;
    /// <summary>Zeit, von der aus „heute“ gilt.</summary>
    NowUtc: TDateTime;
    /// <summary>Auswahl und Suche.</summary>
    Query: TAtlasLocalHistoryQuery;
    /// <summary>Gezeigte Stände, der neueste zuerst.</summary>
    Entries: TArray<TAtlasLocalHistoryEntry>;
    /// <summary>Zahlen über alle Stände.</summary>
    Totals: TAtlasLocalHistoryTotals;
    /// <summary>Kennung des gewählten Stands; 0 ohne.</summary>
    Selected: Integer;
    /// <summary>Stand, zu dem Files gehört; 0, solange sie fehlen.</summary>
    FilesOf: Integer;
    /// <summary>Dateien des gewählten Stands.</summary>
    Files: TArray<TAtlasLocalHistoryFileRow>;
    /// <summary>Eine Rücknahme oder Marke läuft: Die Befehle sind gesperrt.</summary>
    Busy: Boolean;
    /// <summary>Warum sich der Verlauf nicht lesen ließ; '' = gelesen.</summary>
    ReadError: string;
    /// <summary>Fehler der Ablage beim letzten Festhalten; '' ohne.</summary>
    LastError: string;
    /// <summary>Ergebnis des letzten Befehls; '' ohne. Geht den Fehlern vor.</summary>
    Message: string;
    /// <summary>Message nennt einen Fehler.</summary>
    MessageIsBad: Boolean;
    /// <summary>Gewählter Stand; Id 0, wenn die Liste ihn nicht zeigt.</summary>
    function Entry: TAtlasLocalHistoryEntry;
  end;

  /// <summary>Texte, Tönung und gültige Befehle.</summary>
  TAtlasLocalHistoryCells = class
  public
    /// <summary>„heute 14:52“, „gestern 17:20“, „12.12. 17:05“, in einem anderen Jahr mit Jahr.</summary>
    class function Time(const ATimeUtc, ANowUtc: TDateTime): string; static;
    /// <summary>Name eines Stands in einem Satz: wie Time, ohne „heute“.</summary>
    class function Stand(const ATimeUtc, ANowUtc: TDateTime): string; static;
    /// <summary>Name eines Stands, der gespeichert wird: immer mit Datum.</summary>
    class function LastingStand(const ATimeUtc: TDateTime): string; static;
    /// <summary>Spalte „Ereignis“; Marken beginnen mit einer Raute.</summary>
    class function Caption(const AEntry: TAtlasLocalHistoryEntry): string; static;
    /// <summary>Spalte „Dateien“; ein Strich ohne.</summary>
    class function FileCount(ACount: Integer): string; static;
    /// <summary>Tönung der Spalte „Ereignis“.</summary>
    class function EntryTone(AKind: TAtlasLocalHistoryKind): TAtlasLocalHistoryTone; static;
    /// <summary>Spalte „Änderung“: Stand gegen jetzt.</summary>
    class function Change(const ARow: TAtlasLocalHistoryFileRow): string; static;
    /// <summary>Tönung der Spalte „Änderung“.</summary>
    class function ChangeTone(const ARow: TAtlasLocalHistoryFileRow): TAtlasLocalHistoryTone; static;
    /// <summary>Tönung der Spalte „Datei“: gedämpft, wenn sie sich erst nach dem Stand geändert hat.</summary>
    class function FileTone(const ARow: TAtlasLocalHistoryFileRow): TAtlasLocalHistoryTone; static;
    /// <summary>Hinweis zu einer Datei: Pfad und, wenn nötig, warum sie so dasteht.</summary>
    class function Hint(const ARow: TAtlasLocalHistoryFileRow): string; static;
    /// <summary>Statuszeile.</summary>
    class function Status(const AView: TAtlasLocalHistoryView): string; static;
    /// <summary>Zeile über den Ständen: Ergebnis des letzten Befehls oder ein Fehler; '' ohne.</summary>
    class function Notice(const AView: TAtlasLocalHistoryView): string; static;
    /// <summary>Nennt Notice einen Fehler?</summary>
    class function NoticeIsBad(const AView: TAtlasLocalHistoryView): Boolean; static;
    /// <summary>Text statt der Stände, wenn die Liste leer ist.</summary>
    class function EmptyList(const AView: TAtlasLocalHistoryView): string; static;
    /// <summary>Text statt der Dateien, wenn die Liste leer ist.</summary>
    class function EmptyFiles(const AView: TAtlasLocalHistoryView): string; static;
    /// <summary>Überschrift der Dateien.</summary>
    class function FilesHead(const AView: TAtlasLocalHistoryView): string; static;
    /// <summary>Lässt sich die Datei mit jetzt vergleichen?</summary>
    class function CanCompare(const ARow: TAtlasLocalHistoryFileRow): Boolean; static;
    /// <summary>Lässt sich die Datei auf den Stand zurücknehmen?</summary>
    class function CanRestore(const ARow: TAtlasLocalHistoryFileRow): Boolean; static;
    /// <summary>Gelten „Alle Dateien auf den Stand“ und die Befehle zum gewählten Stand?</summary>
    class function CanRestoreAll(const AView: TAtlasLocalHistoryView): Boolean; static;
    /// <summary>Lässt sich eine Marke setzen?</summary>
    class function CanMark(const AView: TAtlasLocalHistoryView): Boolean; static;
  end;

  /// <summary>Höhen der beiden Listen in logischen Pixeln.</summary>
  TAtlasLocalHistoryLayout = class
  public const
    /// <summary>So hoch bleiben die Stände mindestens.</summary>
    cEntriesMinimum = 100;
    /// <summary>So hoch bleiben die Dateien mindestens; darunter rollt der ganze Inhalt.</summary>
    cFilesMinimum = 60;
    /// <summary>Übliche Höhe der Dateien.</summary>
    cFilesHeight = 110;
  public
    /// <summary>Höhe der Dateien, wenn AWanted gewünscht ist und beide Listen zusammen ASpace haben: Die Dateien geben
    /// zuerst nach.</summary>
    class function FilesHeight(AWanted, ASpace: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.DateUtils,
  Atlas.Plugin.Status.Server,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

const
  /// <summary>Steht vor jeder Marke.</summary>
  cMark = '◆ ';
  cSeparator = ' · ';
  cNoFiles = '–';
  /// <summary>Unterschied in Worten; Changed zählt Zeilen.</summary>
  cDifferences: array[TAtlasLocalHistoryDifference] of TAtlasLocalHistoryTextId = (
    TAtlasLocalHistoryTextId.Waiting, TAtlasLocalHistoryTextId.Same, TAtlasLocalHistoryTextId.Waiting,
    TAtlasLocalHistoryTextId.Missing, TAtlasLocalHistoryTextId.Missing, TAtlasLocalHistoryTextId.Created,
    TAtlasLocalHistoryTextId.Unknown, TAtlasLocalHistoryTextId.Unreadable);
  cChangeTones: array[TAtlasLocalHistoryDifference] of TAtlasLocalHistoryTone = (TAtlasLocalHistoryTone.Muted,
    TAtlasLocalHistoryTone.Muted, TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryTone.Warning,
    TAtlasLocalHistoryTone.Muted, TAtlasLocalHistoryTone.Good, TAtlasLocalHistoryTone.Muted,
    TAtlasLocalHistoryTone.Bad);
  cEntryTones: array[TAtlasLocalHistoryKind] of TAtlasLocalHistoryTone = (TAtlasLocalHistoryTone.Normal,
    TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryTone.Good, TAtlasLocalHistoryTone.Bad,
    TAtlasLocalHistoryTone.Good, TAtlasLocalHistoryTone.Bad, TAtlasLocalHistoryTone.Normal,
    TAtlasLocalHistoryTone.Warning, TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryTone.Normal);
  /// <summary>Ereignis ohne Zusatz.</summary>
  cKinds: array[TAtlasLocalHistoryKind] of TAtlasLocalHistoryTextId = (TAtlasLocalHistoryTextId.Baseline,
    TAtlasLocalHistoryTextId.Saved, TAtlasLocalHistoryTextId.BuildOk, TAtlasLocalHistoryTextId.BuildFailed,
    TAtlasLocalHistoryTextId.TestsGreen, TAtlasLocalHistoryTextId.TestsRed, TAtlasLocalHistoryTextId.BeforeEdit,
    TAtlasLocalHistoryTextId.BeforeVcsPlain, TAtlasLocalHistoryTextId.BeforeRestore, TAtlasLocalHistoryTextId.Own);

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function Text(AId: TAtlasLocalHistoryTextId): string;
begin
  Result := TAtlasLocalHistoryTexts.Text(AId);
end;

/// <summary>Text mit Platzhaltern.</summary>
function Fmt(AId: TAtlasLocalHistoryTextId; const AArgs: array of const): string;
begin
  Result := TAtlasLocalHistoryTexts.Fmt(AId, AArgs);
end;

/// <summary>Zeit in Ortszeit nach AFormat.</summary>
function LocalText(const AFormat: string; const ATimeUtc: TDateTime): string;
begin
  Result := FormatDateTime(AFormat, TTimeZone.Local.ToLocalTime(ATimeUtc), TFormatSettings.Invariant);
end;

/// <summary>Kalendertag in Ortszeit.</summary>
function DayOf(const ATimeUtc: TDateTime): Integer;
begin
  Result := Trunc(TTimeZone.Local.ToLocalTime(ATimeUtc));
end;

{ TAtlasLocalHistoryView }

function TAtlasLocalHistoryView.Entry: TAtlasLocalHistoryEntry;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := Default(TAtlasLocalHistoryEntry);
  for mEntry in Entries do
  begin
    if (Selected <> 0) and (mEntry.Id = Selected) then
    begin
      Result := mEntry;
    end;
  end;
end;

{ TAtlasLocalHistoryCells }

class function TAtlasLocalHistoryCells.Time(const ATimeUtc, ANowUtc: TDateTime): string;
begin
  if DayOf(ATimeUtc) = DayOf(ANowUtc) then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.Today, [LocalText('hh:nn', ATimeUtc)]);
  end
  else if DayOf(ATimeUtc) = DayOf(ANowUtc) - 1 then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.Yesterday, [LocalText('hh:nn', ATimeUtc)]);
  end
  else if LocalText('yyyy', ATimeUtc) = LocalText('yyyy', ANowUtc) then
  begin
    Result := LastingStand(ATimeUtc);
  end
  else
  begin
    Result := LocalText(Text(TAtlasLocalHistoryTextId.DateTimeFormat), ATimeUtc);
  end;
end;

class function TAtlasLocalHistoryCells.Stand(const ATimeUtc, ANowUtc: TDateTime): string;
begin
  if DayOf(ATimeUtc) = DayOf(ANowUtc) then
  begin
    Result := LocalText('hh:nn', ATimeUtc);
  end
  else
  begin
    Result := Time(ATimeUtc, ANowUtc);
  end;
end;

class function TAtlasLocalHistoryCells.LastingStand(const ATimeUtc: TDateTime): string;
begin
  Result := LocalText(Text(TAtlasLocalHistoryTextId.DayTimeFormat), ATimeUtc);
end;

class function TAtlasLocalHistoryCells.Caption(const AEntry: TAtlasLocalHistoryEntry): string;
begin
  Result := Text(cKinds[AEntry.Kind]);
  if AEntry.Text <> '' then
  begin
    case AEntry.Kind of
      TAtlasLocalHistoryKind.Baseline, TAtlasLocalHistoryKind.Saved, TAtlasLocalHistoryKind.BuildOk,
        TAtlasLocalHistoryKind.BuildFailed:
        Result := Result + cSeparator + AEntry.Text;
      TAtlasLocalHistoryKind.TestsGreen, TAtlasLocalHistoryKind.TestsRed:
        Result := Result + ' (' + AEntry.Text + ')';
      TAtlasLocalHistoryKind.BeforeEdit, TAtlasLocalHistoryKind.Own:
        Result := Result + ': ' + AEntry.Text;
      TAtlasLocalHistoryKind.BeforeVcs:
        Result := Fmt(TAtlasLocalHistoryTextId.BeforeVcs, [AEntry.Text]);
      TAtlasLocalHistoryKind.BeforeRestore:
        Result := Fmt(TAtlasLocalHistoryTextId.BeforeRestoreTo, [AEntry.Text]);
    end;
  end;
  if AEntry.Kind in cAtlasLocalHistoryMarks then
  begin
    Result := cMark + Result;
  end;
end;

class function TAtlasLocalHistoryCells.FileCount(ACount: Integer): string;
begin
  Result := cNoFiles;
  if ACount > 0 then
  begin
    Result := ACount.ToString;
  end;
end;

class function TAtlasLocalHistoryCells.EntryTone(AKind: TAtlasLocalHistoryKind): TAtlasLocalHistoryTone;
begin
  Result := cEntryTones[AKind];
end;

class function TAtlasLocalHistoryCells.Change(const ARow: TAtlasLocalHistoryFileRow): string;
begin
  if ARow.Measure.Difference <> TAtlasLocalHistoryDifference.Changed then
  begin
    Result := Text(cDifferences[ARow.Measure.Difference]);
  end
  else if ARow.Measure.Removed = 0 then
  begin
    Result := Format('+%d', [ARow.Measure.Added]);
  end
  else if ARow.Measure.Added = 0 then
  begin
    Result := Format('−%d', [ARow.Measure.Removed]);
  end
  else
  begin
    Result := Format('+%d −%d', [ARow.Measure.Added, ARow.Measure.Removed]);
  end;
end;

class function TAtlasLocalHistoryCells.ChangeTone(const ARow: TAtlasLocalHistoryFileRow): TAtlasLocalHistoryTone;
begin
  Result := cChangeTones[ARow.Measure.Difference];
end;

class function TAtlasLocalHistoryCells.FileTone(const ARow: TAtlasLocalHistoryFileRow): TAtlasLocalHistoryTone;
begin
  Result := TAtlasLocalHistoryTone.Normal;
  if not ARow.OfEntry then
  begin
    Result := TAtlasLocalHistoryTone.Muted;
  end;
end;

class function TAtlasLocalHistoryCells.Hint(const ARow: TAtlasLocalHistoryFileRow): string;
var
  mReason: string;
begin
  mReason := '';
  case ARow.Measure.Difference of
    TAtlasLocalHistoryDifference.Created:
      mReason := Text(TAtlasLocalHistoryTextId.HintCreated);
    TAtlasLocalHistoryDifference.Unknown:
      mReason := Text(TAtlasLocalHistoryTextId.HintUnknown);
    TAtlasLocalHistoryDifference.Missing:
      mReason := Text(TAtlasLocalHistoryTextId.HintMissing);
    TAtlasLocalHistoryDifference.Gone:
      mReason := Text(TAtlasLocalHistoryTextId.HintGone);
    TAtlasLocalHistoryDifference.Unreadable:
      mReason := ARow.Measure.Error;
  else
    if not ARow.OfEntry then
    begin
      mReason := Text(TAtlasLocalHistoryTextId.HintLater);
    end;
  end;
  Result := ARow.Relative;
  if mReason <> '' then
  begin
    Result := Result + sLineBreak + mReason;
  end;
end;

class function TAtlasLocalHistoryCells.Status(const AView: TAtlasLocalHistoryView): string;
begin
  Result := '';
  if AView.Root <> '' then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.Folder, [AView.Root]);
  end;
  if AView.Totals.Stands > 0 then
  begin
    Result := string.Join(cSeparator, TArray<string>.Create(
      TAtlasLocalHistoryTexts.Counted(TAtlasLocalHistoryTextId.StandOne, TAtlasLocalHistoryTextId.StandMany,
      AView.Totals.Stands), TAtlasLocalHistoryTexts.Counted(TAtlasLocalHistoryTextId.MarkOne,
      TAtlasLocalHistoryTextId.MarkMany, AView.Totals.Marks),
      TAtlasLocalHistoryTexts.Counted(TAtlasLocalHistoryTextId.DayOne, TAtlasLocalHistoryTextId.DayMany,
      AView.Totals.Days), TAtlasServerTexts.Megabytes(AView.Totals.Bytes, FormatSettings), Result));
  end;
end;

class function TAtlasLocalHistoryCells.Notice(const AView: TAtlasLocalHistoryView): string;
begin
  Result := AView.Message;
  if (Result = '') and (AView.ReadError <> '') then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.NotRead, [AView.ReadError]);
  end;
  if (Result = '') and (AView.LastError <> '') then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.NotKept, [AView.LastError]);
  end;
end;

class function TAtlasLocalHistoryCells.NoticeIsBad(const AView: TAtlasLocalHistoryView): Boolean;
begin
  Result := AView.MessageIsBad or (AView.Message = '');
end;

class function TAtlasLocalHistoryCells.EmptyList(const AView: TAtlasLocalHistoryView): string;
begin
  case AView.Phase of
    TAtlasLocalHistoryPhase.Loading:
      Result := Text(TAtlasLocalHistoryTextId.Loading);
    TAtlasLocalHistoryPhase.Off:
      Result := Text(TAtlasLocalHistoryTextId.Off);
    TAtlasLocalHistoryPhase.NoFolder:
      Result := Text(TAtlasLocalHistoryTextId.NoFolder);
  else
    Result := Text(TAtlasLocalHistoryTextId.EmptyList);
    if AView.Totals.Stands > 0 then
    begin
      Result := Text(TAtlasLocalHistoryTextId.EmptyFilter);
    end;
  end;
end;

class function TAtlasLocalHistoryCells.EmptyFiles(const AView: TAtlasLocalHistoryView): string;
begin
  Result := '';
  if AView.Entry.Id <> 0 then
  begin
    Result := Text(TAtlasLocalHistoryTextId.FilesLoading);
    if AView.FilesOf = AView.Selected then
    begin
      Result := Text(TAtlasLocalHistoryTextId.FilesNone);
    end;
  end;
end;

class function TAtlasLocalHistoryCells.FilesHead(const AView: TAtlasLocalHistoryView): string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  mEntry := AView.Entry;
  Result := Text(TAtlasLocalHistoryTextId.FilesHeadPlain);
  if mEntry.Id <> 0 then
  begin
    Result := Fmt(TAtlasLocalHistoryTextId.FilesHead, [Stand(mEntry.TimeUtc, AView.NowUtc)]);
  end;
end;

class function TAtlasLocalHistoryCells.CanCompare(const ARow: TAtlasLocalHistoryFileRow): Boolean;
begin
  Result := not (ARow.Measure.Difference in [TAtlasLocalHistoryDifference.Gone,
    TAtlasLocalHistoryDifference.Unknown, TAtlasLocalHistoryDifference.Unreadable]);
end;

class function TAtlasLocalHistoryCells.CanRestore(const ARow: TAtlasLocalHistoryFileRow): Boolean;
begin
  Result := ARow.Known and not ARow.Version.Deleted and (ARow.Measure.Difference in
    [TAtlasLocalHistoryDifference.Waiting, TAtlasLocalHistoryDifference.Changed,
    TAtlasLocalHistoryDifference.Missing]);
end;

class function TAtlasLocalHistoryCells.CanRestoreAll(const AView: TAtlasLocalHistoryView): Boolean;
begin
  Result := CanMark(AView) and (AView.Entry.Id <> 0);
end;

class function TAtlasLocalHistoryCells.CanMark(const AView: TAtlasLocalHistoryView): Boolean;
begin
  Result := (AView.Phase = TAtlasLocalHistoryPhase.Ready) and not AView.Busy;
end;

{ TAtlasLocalHistoryLayout }

class function TAtlasLocalHistoryLayout.FilesHeight(AWanted, ASpace: Integer): Integer;
begin
  Result := Max(cFilesMinimum, Min(AWanted, ASpace - cEntriesMinimum));
end;

end.
