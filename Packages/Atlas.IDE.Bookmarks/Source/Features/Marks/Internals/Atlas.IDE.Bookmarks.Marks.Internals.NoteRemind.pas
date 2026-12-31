/// <summary>Erinnerungen an persönliche Notizen ohne VCL und OTA: Eingabe prüfen, Bedingungen auswerten,
/// Fälligkeit.</summary>
/// <remarks>
/// Erinnerungen an persönliche Notizen (#2553), ohne VCL und Open Tools API: Eingabe prüfen und normieren, die
/// Bedingungen auswerten (Datum, Issue geschlossen, Branch gemergt) und entscheiden, ob eine Notiz fällig ist und ob
/// sie gemeldet wird. Die Zustände von Issue und Branch liefert die Shell (Tracker bzw. Versionsverwaltung über die
/// Verträge von Base); fehlt das Modul, bleibt die Bedingung offen (Missing).
///
/// Regeln:
/// - Fällig ist eine Notiz, wenn ihre Bedingung eingetreten ist und „Später erinnern“ (NotBefore) vorbei ist.
/// - Gemeldet wird sie einmal: beim ersten Fälligwerden (Reminded = 0). „Später erinnern“ setzt Reminded zurück,
///   eine neue Erinnerung im Dialog ebenso.
/// - Branch gemergt: Git, wenn der Branch keine Commits mehr vor dem Hauptbranch hat; SVN, wenn alle eigenen
///   Revisionen des Branchs übernommen sind oder er unter ^/branches fehlt (nach dem Reintegrieren entfernt). Ein
///   Branch ohne eigene Revision und ein Server ohne Merge-Verfolgung (Abstand unbekannt) warten bis dahin.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasNoteReminds = class
  public const
    /// <summary>„Später erinnern“ in Tagen.</summary>
    cTomorrowDays = 1;
    cNextWeekDays = 7;
  public
    /// <summary>"2026-12-24" (auch mit Leerraum am Rand) als Tag; False bei anderem Format oder ungültigem Tag.
    /// </summary>
    class function ParseDay(const AText: string; out ADay: TDateTime): Boolean; static;
    /// <summary>Tag als "2026-12-24".</summary>
    class function DayText(ADay: TDateTime): string; static;
    /// <summary>Wert ohne Leerraum; Issue: reine Zahl wird "#1234"; Date: als "2026-12-24".</summary>
    class function Normalize(const ARemind: TAtlasNoteRemind): TAtlasNoteRemind; static;
    /// <summary>Ohne Erinnerung oder mit gültigem Wert.</summary>
    class function IsValid(const ARemind: TAtlasNoteRemind): Boolean; static;
    /// <summary>Gleiche Art und gleicher Wert (ohne NotBefore).</summary>
    class function SameRemind(const A, B: TAtlasNoteRemind): Boolean; static;
    /// <summary>"date", "issue", "merged"; '' ohne.</summary>
    class function KindName(AKind: TAtlasNoteRemindKind): string; static;
    /// <summary>Art aus dem Namen (ohne Groß-/Kleinschreibung); None bei unbekanntem.</summary>
    class function KindOf(const AName: string): TAtlasNoteRemindKind; static;
    /// <summary>Datum erreicht? ATodayLocal: heutiger Tag (Ortszeit).</summary>
    class function DateCheck(const ARemind: TAtlasNoteRemind; ATodayLocal: TDateTime): TAtlasNoteCheckResult; static;
    /// <summary>Zustand eines Issues aus dem Tracker als Bedingung.</summary>
    class function IssueCheck(AStatus: TAtlasIssueWorkStatus): TAtlasNoteCheckResult; static;
    /// <summary>Branch gemergt? AGit: Git (sonst SVN); AFound: Branch vorhanden; AAhead: Commits vor dem
    /// Hauptbranch, -1 unbekannt (SVN ohne Merge-Verfolgung oder ohne eigene Revision: gemergt, sobald der Branch
    /// fehlt).</summary>
    class function MergedCheck(const ABranch: string; AGit, AFound: Boolean; AAhead: Integer): TAtlasNoteCheckResult;
      static;
    /// <summary>Bedingung eingetreten und „Später“ vorbei.</summary>
    class function Due(const ARemind: TAtlasNoteRemind; ACheck: TAtlasNoteCheck; ANowUtc: TDateTime): Boolean; static;
    /// <summary>Fällig und noch nicht gemeldet.</summary>
    class function ShouldNotify(ADue: Boolean; AReminded: TDateTime): Boolean; static;
    /// <summary>„Später erinnern“: ADays Tage ab ANowUtc.</summary>
    class function Snooze(const ARemind: TAtlasNoteRemind; ADays: Integer; ANowUtc: TDateTime): TAtlasNoteRemind;
      static;
    /// <summary>„on 2026-12-24“, „when issue #12 is closed“, „when branch x is merged“; '' ohne.</summary>
    class function Describe(const ARemind: TAtlasNoteRemind): string; static;
    /// <summary>Stand für den Dialog: „Due: …“ bzw. „Waiting: …“ mit Grund; '' ohne Erinnerung.</summary>
    class function StateText(const ARemind: TAtlasNoteRemind; const ACheck: TAtlasNoteCheckResult;
      ADue: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.Timestamps,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

const
  cKindNames: array[TAtlasNoteRemindKind] of string = ('', 'date', 'issue', 'merged');
  /// <summary>Länge von "2026-12-24"; TTextTimestamp.TryParseDate liest nur den Anfang.</summary>
  cDayTextLength = 10;

{ TAtlasNoteReminds }

class function TAtlasNoteReminds.ParseDay(const AText: string; out ADay: TDateTime): Boolean;
begin
  ADay := 0;
  Result := (Length(Trim(AText)) = cDayTextLength) and TTextTimestamp.TryParseDate(AText, ADay);
  if not Result then
  begin
    ADay := 0;
  end;
end;

class function TAtlasNoteReminds.DayText(ADay: TDateTime): string;
var
  mYear, mMonth, mDayNo: Word;
begin
  DecodeDate(ADay, mYear, mMonth, mDayNo);
  Result := Format('%.4d-%.2d-%.2d', [mYear, mMonth, mDayNo]);
end;

class function TAtlasNoteReminds.Normalize(const ARemind: TAtlasNoteRemind): TAtlasNoteRemind;
var
  mNumber: Integer;
  mDay: TDateTime;
begin
  Result := ARemind;
  Result.Value := Trim(ARemind.Value);
  case Result.Kind of
    TAtlasNoteRemindKind.None:
      begin
        Result.Value := '';
        Result.NotBefore := 0;
      end;
    TAtlasNoteRemindKind.Date:
      if ParseDay(Result.Value, mDay) then
      begin
        Result.Value := DayText(mDay);
      end;
    TAtlasNoteRemindKind.Issue:
      // Nur die Nummer: wie GitHub "#1234"; YouTrack-Kennungen ("ATL-12") bleiben.
      if TryStrToInt(Result.Value, mNumber) and (mNumber > 0) then
      begin
        Result.Value := '#' + IntToStr(mNumber);
      end;
    TAtlasNoteRemindKind.Merged:
      // Branchnamen bleiben, wie sie sind.
      ;
  end;
end;

class function TAtlasNoteReminds.IsValid(const ARemind: TAtlasNoteRemind): Boolean;
var
  mDay: TDateTime;
begin
  case ARemind.Kind of
    TAtlasNoteRemindKind.None:
      Result := True;
    TAtlasNoteRemindKind.Date:
      Result := ParseDay(ARemind.Value, mDay);
  else
    Result := (Trim(ARemind.Value) <> '') and (Pos(' ', Trim(ARemind.Value)) = 0);
  end;
end;

class function TAtlasNoteReminds.SameRemind(const A, B: TAtlasNoteRemind): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Value = B.Value);
end;

class function TAtlasNoteReminds.KindName(AKind: TAtlasNoteRemindKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TAtlasNoteReminds.KindOf(const AName: string): TAtlasNoteRemindKind;
var
  mKind: TAtlasNoteRemindKind;
begin
  Result := TAtlasNoteRemindKind.None;
  for mKind := Succ(TAtlasNoteRemindKind.None) to High(TAtlasNoteRemindKind) do
  begin
    if SameText(Trim(AName), cKindNames[mKind]) then
    begin
      Result := mKind;
      Exit;
    end;
  end;
end;

class function TAtlasNoteReminds.DateCheck(const ARemind: TAtlasNoteRemind;
  ATodayLocal: TDateTime): TAtlasNoteCheckResult;
var
  mDay: TDateTime;
begin
  if not ParseDay(ARemind.Value, mDay) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown, '');
  end
  else if Trunc(ATodayLocal) >= Trunc(mDay) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, '');
  end
  else
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Waiting, '');
  end;
end;

class function TAtlasNoteReminds.IssueCheck(AStatus: TAtlasIssueWorkStatus): TAtlasNoteCheckResult;
begin
  case AStatus of
    TAtlasIssueWorkStatus.Open:
      Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Waiting, '');
    TAtlasIssueWorkStatus.Resolved:
      Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, '');
  else
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown,
      TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindIssueUnknown));
  end;
end;

class function TAtlasNoteReminds.MergedCheck(const ABranch: string; AGit, AFound: Boolean;
  AAhead: Integer): TAtlasNoteCheckResult;
begin
  if not AGit and (AAhead < 0) then
  begin
    // SVN ohne bekannten Abstand: Nach dem Reintegrieren wird der Branch üblicherweise entfernt.
    if AFound then
    begin
      Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Waiting,
        TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindSvnWaiting));
    end
    else
    begin
      Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, '');
    end;
  end
  else if not AFound then
  begin
    // Git: Ein unbekannter Name (Tippfehler) soll nicht sofort melden.
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown,
      TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindBranchNotFound, [ABranch]));
  end
  else if AAhead = 0 then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, '');
  end
  else if AAhead > 0 then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Waiting, '');
  end
  else
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown, '');
  end;
end;

class function TAtlasNoteReminds.Due(const ARemind: TAtlasNoteRemind; ACheck: TAtlasNoteCheck;
  ANowUtc: TDateTime): Boolean;
begin
  Result := (ARemind.Kind <> TAtlasNoteRemindKind.None) and (ACheck = TAtlasNoteCheck.Met) and
    ((ARemind.NotBefore = 0) or (ANowUtc >= ARemind.NotBefore));
end;

class function TAtlasNoteReminds.ShouldNotify(ADue: Boolean; AReminded: TDateTime): Boolean;
begin
  Result := ADue and (AReminded = 0);
end;

class function TAtlasNoteReminds.Snooze(const ARemind: TAtlasNoteRemind; ADays: Integer;
  ANowUtc: TDateTime): TAtlasNoteRemind;
begin
  Result := ARemind;
  Result.NotBefore := IncDay(ANowUtc, ADays);
end;

class function TAtlasNoteReminds.Describe(const ARemind: TAtlasNoteRemind): string;
begin
  case ARemind.Kind of
    TAtlasNoteRemindKind.Date:
      Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindOnDate, [ARemind.Value]);
    TAtlasNoteRemindKind.Issue:
      Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindIssue, [ARemind.Value]);
    TAtlasNoteRemindKind.Merged:
      Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindMerged, [ARemind.Value]);
  else
    Result := '';
  end;
end;

class function TAtlasNoteReminds.StateText(const ARemind: TAtlasNoteRemind; const ACheck: TAtlasNoteCheckResult;
  ADue: Boolean): string;
var
  mWhat: string;
begin
  Result := '';
  if ARemind.Kind = TAtlasNoteRemindKind.None then
  begin
    Exit;
  end;
  mWhat := Describe(ARemind);
  if ACheck.Reason <> '' then
  begin
    mWhat := mWhat + ' · ' + ACheck.Reason;
  end;
  if ADue then
  begin
    Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindDue, [mWhat]);
  end
  else
  begin
    Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindWaiting, [mWhat]);
  end;
end;

end.
