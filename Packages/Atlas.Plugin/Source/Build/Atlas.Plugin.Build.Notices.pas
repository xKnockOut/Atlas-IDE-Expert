/// <summary>Einträge „Build fertig“ und „Hintergrundprüfung“ für die Benachrichtigungszentrale.</summary>
/// <remarks>
/// Einträge der Quellen „Build fertig“ (#535) und „Hintergrundprüfung“ (#548)
/// für die Benachrichtigungszentrale (#601), ohne VCL und Open Tools API: aus
/// den Compilermeldungen eines Laufs (#528) Zahlen, Schwere, Art des Eintrags
/// und die erste Fehlermeldung als Ziel für „Zum Fehler“. Die Texte setzt die
/// IDE-Schicht in der Sprache der Oberfläche zusammen.
/// - Build des Benutzers: immer ein Eintrag (Fehler rot, Warnungen gelb, sonst
///   Info); ohne lesbare Meldungen „fehlgeschlagen“ bzw. „erfolgreich“.
/// - Build des Benutzers mit lesbaren Meldungen nach der Bewertung von #530
///   (FromVerdict, Atlas.Plugin.Build.Verdict): Meldungen in der Basislinie
///   zählen nicht; lassen build.zeroHints oder build.warningsAsErrors den
///   Build scheitern, ist der Eintrag rot (Rejected) mit „Zur Meldung“.
/// - Hintergrundprüfung: nur bei Fehlern, und einmal „wieder fehlerfrei“, wenn
///   die vorige Prüfung desselben Projekts Fehler hatte; sonst nichts (sie
///   läuft nach jedem Speichern).
/// </remarks>
unit Atlas.Plugin.Build.Notices;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Verdict,
  Atlas.Plugin.Notifications.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art des Eintrags: None = keiner; Errors/Warnings/Succeeded/Failed für Builds, CheckErrors und
  /// CheckClean für die Hintergrundprüfung; Rejected: der Compiler meldet Erfolg, die Bewertung von #530 nicht.
  /// </summary>
  TAtlasBuildNoticeKind = (None, Errors, Warnings, Succeeded, Failed, CheckErrors, CheckClean, Rejected);
{$SCOPEDENUMS OFF}

  TAtlasBuildNotice = record
    Kind: TAtlasBuildNoticeKind;
    Severity: TAtlasNotificationSeverity;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    /// <summary>Warnungen und Hinweise in der Basislinie (#530), nicht gezählt.</summary>
    Baselined: Integer;
    /// <summary>Grund bei Rejected.</summary>
    Reason: TAtlasBuildVerdictReason;
    /// <summary>Erster Code aus build.warningsAsErrors bei Reason WarningsAsErrors.</summary>
    PromotedCode: string;
    /// <summary>Erste Meldung mit Schwere Fehler (Error oder Fatal) und Datei, bei FromVerdict die maßgebliche
    /// Meldung (TAtlasBuildVerdict.First); HasTarget False ohne.</summary>
    HasTarget: Boolean;
    Target: TAtlasCompilerMessage;
  end;

  TAtlasBuildNotices = class
  public
    /// <summary>Eintrag nach einem Lauf. ABackground: Hintergrundprüfung (#548); APreviousErrors: Fehler der
    /// vorigen Hintergrundprüfung desselben Projekts (-1 = unbekannt). AReadable: Meldungen waren lesbar.</summary>
    class function FromRun(const AMessages: TArray<TAtlasCompilerMessage>; ASucceeded, AReadable,
      ABackground: Boolean; APreviousErrors: Integer): TAtlasBuildNotice; static;
    /// <summary>Eintrag nach einem Build des Benutzers mit lesbaren Meldungen, bewertet nach #530.</summary>
    class function FromVerdict(const AMessages: TArray<TAtlasCompilerMessage>;
      const AVerdict: TAtlasBuildVerdict): TAtlasBuildNotice; static;
    /// <summary>Quelle des Eintrags: "check" für die Hintergrundprüfung, sonst "build".</summary>
    class function SourceOf(ABackground: Boolean): string; static;
  end;

implementation

uses
  Atlas.Plugin.Notifications.Sources;

{ TAtlasBuildNotices }

class function TAtlasBuildNotices.FromVerdict(const AMessages: TArray<TAtlasCompilerMessage>;
  const AVerdict: TAtlasBuildVerdict): TAtlasBuildNotice;
begin
  Result := Default(TAtlasBuildNotice);
  Result.Errors := AVerdict.Errors;
  Result.Warnings := AVerdict.Warnings;
  Result.Hints := AVerdict.Hints;
  Result.Baselined := AVerdict.Baselined;
  Result.Reason := AVerdict.Reason;
  Result.PromotedCode := AVerdict.PromotedCode;
  Result.HasTarget := (AVerdict.First >= 0) and (AVerdict.First <= High(AMessages));
  if Result.HasTarget then
  begin
    Result.Target := AMessages[AVerdict.First];
  end;
  case AVerdict.Reason of
    TAtlasBuildVerdictReason.CompilerFailed:
      begin
        Result.Severity := TAtlasNotificationSeverity.Error;
        if Result.Errors > 0 then
        begin
          Result.Kind := TAtlasBuildNoticeKind.Errors;
        end
        else
        begin
          Result.Kind := TAtlasBuildNoticeKind.Failed;
        end;
      end;
    TAtlasBuildVerdictReason.WarningsAsErrors, TAtlasBuildVerdictReason.ZeroHints:
      begin
        Result.Severity := TAtlasNotificationSeverity.Error;
        Result.Kind := TAtlasBuildNoticeKind.Rejected;
      end;
  else
    if Result.Warnings > 0 then
    begin
      Result.Kind := TAtlasBuildNoticeKind.Warnings;
      Result.Severity := TAtlasNotificationSeverity.Warning;
    end
    else
    begin
      Result.Kind := TAtlasBuildNoticeKind.Succeeded;
      Result.Severity := TAtlasNotificationSeverity.Info;
    end;
  end;
end;

/// <summary>Zahlen nach Schwere und erste Fehlermeldung mit Datei als Ziel.</summary>
function Counted(const AMessages: TArray<TAtlasCompilerMessage>): TAtlasBuildNotice;
var
  mItem: TAtlasCompilerMessage;
begin
  Result := Default(TAtlasBuildNotice);
  Result.Severity := TAtlasNotificationSeverity.Info;
  for mItem in AMessages do
    case mItem.Severity of
      TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal:
        begin
          Inc(Result.Errors);
          if not Result.HasTarget and (mItem.FileName <> '') then
          begin
            Result.HasTarget := True;
            Result.Target := mItem;
          end;
        end;
      TAtlasCompilerSeverity.Warning:
        Inc(Result.Warnings);
      TAtlasCompilerSeverity.Hint:
        Inc(Result.Hints);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
end;

/// <summary>Hintergrundprüfung: nur bei Fehlern, und einmal „wieder fehlerfrei“ (AClean).</summary>
procedure ClassifyCheck(var ANotice: TAtlasBuildNotice; AClean: Boolean);
begin
  if ANotice.Errors > 0 then
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.CheckErrors;
    ANotice.Severity := TAtlasNotificationSeverity.Error;
  end
  else if AClean then
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.CheckClean;
  end
  else
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.None;
  end;
end;

/// <summary>Build des Benutzers: immer ein Eintrag.</summary>
procedure ClassifyBuild(var ANotice: TAtlasBuildNotice; ASucceeded: Boolean);
begin
  if ANotice.Errors > 0 then
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.Errors;
    ANotice.Severity := TAtlasNotificationSeverity.Error;
  end
  else if not ASucceeded then
  begin
    // Fehlgeschlagen ohne lesbare Fehlermeldung (z. B. Linker, abgebrochen).
    ANotice.Kind := TAtlasBuildNoticeKind.Failed;
    ANotice.Severity := TAtlasNotificationSeverity.Error;
  end
  else if ANotice.Warnings > 0 then
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.Warnings;
    ANotice.Severity := TAtlasNotificationSeverity.Warning;
  end
  else
  begin
    ANotice.Kind := TAtlasBuildNoticeKind.Succeeded;
  end;
end;
class function TAtlasBuildNotices.FromRun(const AMessages: TArray<TAtlasCompilerMessage>; ASucceeded, AReadable,
  ABackground: Boolean; APreviousErrors: Integer): TAtlasBuildNotice;
begin
  Result := Counted(AMessages);
  if ABackground then
  begin
    ClassifyCheck(Result, AReadable and ASucceeded and (APreviousErrors > 0));
  end
  else
  begin
    ClassifyBuild(Result, ASucceeded);
  end;
end;

class function TAtlasBuildNotices.SourceOf(ABackground: Boolean): string;
begin
  if ABackground then
  begin
    Result := TAtlasNotificationSources.cCheck;
  end
  else
  begin
    Result := TAtlasNotificationSources.cBuild;
  end;
end;

end.
