/// <summary>Stand eines Projekts in seine Zusammenfassung schreiben: Compile, Versionsverwaltung und
/// Regeltreffer.</summary>
/// <remarks>
/// Stand eines Projekts in seine Zusammenfassung schreiben (#528, #571, #97): Ergebnis eines Compiles, Stand der
/// Versionsverwaltung, Regeltreffer im Projektordner. Im Kern (#1455): Die Zusammenfassungen schreibt
/// Base auch ohne die Willkommensseite; Willkommensseite, Projektverlauf und die Module lesen sie.
/// - Versionsverwaltung: Head, Tags und Änderungen mit je cVcsCallTimeoutMs; geänderte Dateien zählen nur im
///   Projektordner (eine Arbeitskopie kann mehrere Projekte enthalten). Eine Abfrage, die nicht binnen
///   cVcsQueryLimitMs zurückkommt, gilt als beendet.</remarks>
unit Atlas.IDE.Base.Core.Projects.Recording;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Store,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Art eines Compiles für RecordCompile: Hintergrundprüfung (#548) oder Build mit Art, Konfiguration
  /// und Plattform.</summary>
  TAtlasProjectCompileRun = record
    Background: Boolean;
    Succeeded: Boolean;
    Kind: string;
    Configuration: string;
    Platform: string;
    /// <summary>Lauf im Hintergrund (ABackground) oder vom Benutzer, mit Ergebnis, Art, Konfiguration und
    /// Plattform.</summary>
    class function Create(ABackground, ASucceeded: Boolean; const AKind, AConfiguration,
      APlatform: string): TAtlasProjectCompileRun; static;
  end;

  TAtlasProjectRecording = class
  public const
    /// <summary>Zeitlimit je Aufruf (Head, TagsAtHead, Changes); zusammen höchstens 3 s je Projekt.</summary>
    cVcsCallTimeoutMs = 1000;
    /// <summary>Frühestens nach dieser Zeit fragt die Seite dasselbe Projekt erneut ab.</summary>
    cVcsRefreshMs = 60000;
    /// <summary>Spätestens dann gilt eine Abfrage als beendet, auch ohne Ergebnis (drei Aufrufe mit Zeitlimit
    /// plus Reserve).</summary>
    cVcsQueryLimitMs = 5000;
  public
    /// <summary>Ergebnis eines Compiles in die Zusammenfassung: ARun.Background (Hintergrundprüfung, #548) setzt
    /// "check", sonst "build". Fehler zählen mit schweren Fehlern (Fatal).</summary>
    class procedure RecordCompile(var ASummary: TAtlasProjectSummary;
      const AMessages: TArray<TAtlasCompilerMessage>; const ARun: TAtlasProjectCompileRun; ANowUtc: TDateTime); static;
    /// <summary>Head und Änderungen abfragen (startet Prozesse: nur im Hintergrund). True mit AState, wenn das
    /// Ergebnis gilt (auch „none“); False bei Fehler, Zeitüberschreitung oder fehlendem Programm.</summary>
    class function Probe(const AVcs: IAtlasVersionControl; ANowUtc: TDateTime;
      out AState: TAtlasProjectVcs): Boolean; overload; static;
    /// <summary>Wie oben; geänderte Dateien nur unterhalb von AFolder (Projektordner; '' = alle).</summary>
    class function Probe(const AVcs: IAtlasVersionControl; const AFolder: string; ANowUtc: TDateTime;
      out AState: TAtlasProjectVcs): Boolean; overload; static;
    /// <summary>Läuft eine Abfrage, die bei AStartedMs begann (Tick in ms), bei ANowMs noch?</summary>
    class function QueryRunning(AStartedMs, ANowMs: UInt64): Boolean; static;
    /// <summary>Dauer eines Builds für die Zusammenfassung (#758): mehr als 24 Tage gibt es nicht, ungültige Werte
    /// (0 und weniger, ab MaxInt) gelten als unbekannt (0).</summary>
    class function BuildDurationMs(ADurationMs: Int64): Integer; static;
    /// <summary>Dauer eines Builds für die Projektgruppe: der ganze Lauf („Alle erzeugen“), ohne Angabe die des
    /// Projekts.</summary>
    class function GroupDurationMs(AGroupMs, AProjectMs: Int64): Int64; static;
    /// <summary>Atlas-Regeltreffer: Code einer Regel, nicht vom Compiler, kein inaktiver Bereich.</summary>
    class function IsRuleHit(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Regeltreffer in den Dateien von AStore unterhalb von AFolder. False (unbekannt), wenn dort keine
    /// Datei geprüft ist.</summary>
    class function CountRuleHits(AStore: TAtlasProblemStore; const AFolder: string;
      out AHits: Integer): Boolean; static;
    /// <summary>Neue Regeltreffer gegenüber der Baseline in die Zusammenfassung ("rules").</summary>
    class procedure RecordRules(var ASummary: TAtlasProjectSummary; AHits: Integer; ANowUtc: TDateTime); static;
  end;

implementation

uses
  Atlas.Plugin.Projects.Summary.Json;

{ TAtlasProjectCompileRun }

class function TAtlasProjectCompileRun.Create(ABackground, ASucceeded: Boolean; const AKind, AConfiguration,
  APlatform: string): TAtlasProjectCompileRun;
begin
  Result.Background := ABackground;
  Result.Succeeded := ASucceeded;
  Result.Kind := AKind;
  Result.Configuration := AConfiguration;
  Result.Platform := APlatform;
end;

{ TAtlasProjectRecording }

class procedure TAtlasProjectRecording.RecordCompile(var ASummary: TAtlasProjectSummary;
  const AMessages: TArray<TAtlasCompilerMessage>; const ARun: TAtlasProjectCompileRun; ANowUtc: TDateTime);
var
  mMessage: TAtlasCompilerMessage;
  mErrors, mWarnings, mHints: Integer;
  mFirst: TAtlasProjectLocation;
  mReferences: TArray<TAtlasProjectBuildReference>;
begin
  mErrors := 0;
  mWarnings := 0;
  mHints := 0;
  mFirst := Default(TAtlasProjectLocation);
  for mMessage in AMessages do
    case mMessage.Severity of
      TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal:
        begin
          Inc(mErrors);
          // Erste Fehlermeldung mit Datei; ohne Datei kein Sprungziel.
          if mFirst.IsEmpty and (mMessage.FileName <> '') then
          begin
            mFirst.FileName := mMessage.FileName;
            mFirst.Line := mMessage.Line;
            mFirst.Column := mMessage.Column;
            mFirst.Code := mMessage.Code;
            mFirst.Text := mMessage.Text;
          end;
        end;
      TAtlasCompilerSeverity.Warning:
        Inc(mWarnings);
      TAtlasCompilerSeverity.Hint:
        Inc(mHints);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  if ARun.Background then
  begin
    ASummary.Check := TAtlasProjectCheck.Empty;
    ASummary.Check.Known := True;
    ASummary.Check.At := ANowUtc;
    ASummary.Check.Errors := mErrors;
    ASummary.Check.First := mFirst;
    Exit;
  end;
  // Die Vergleichsstände (#2637) überleben jeden Build; das Modul Build-Pipeline schreibt sie nach dem Vergleich.
  mReferences := ASummary.Build.References;
  ASummary.Build := TAtlasProjectBuild.Empty;
  ASummary.Build.References := mReferences;
  ASummary.Build.Known := True;
  ASummary.Build.At := ANowUtc;
  ASummary.Build.Kind := ARun.Kind;
  ASummary.Build.Configuration := ARun.Configuration;
  ASummary.Build.Platform := ARun.Platform;
  ASummary.Build.Succeeded := ARun.Succeeded;
  ASummary.Build.Errors := mErrors;
  ASummary.Build.Warnings := mWarnings;
  ASummary.Build.Hints := mHints;
  ASummary.Build.First := mFirst;
end;

/// <summary>Tags am HEAD, durch Komma getrennt; '' ohne die Fähigkeit (SVN, keine Versionsverwaltung), ohne Tag und
/// bei einem Fehler (#2642).</summary>
function TagsAtHead(const AVcs: IAtlasVersionControl): string;
var
  mTags: IAtlasVcsTags;
  mNames: TArray<string>;
begin
  Result := '';
  if Supports(AVcs, IAtlasVcsTags, mTags) and (mTags.TagsAtHead(mNames) = TAtlasVcsOutcome.Ok) then
  begin
    Result := string.Join(',', mNames);
  end;
end;

class function TAtlasProjectRecording.Probe(const AVcs: IAtlasVersionControl; ANowUtc: TDateTime;
  out AState: TAtlasProjectVcs): Boolean;
begin
  Result := Probe(AVcs, '', ANowUtc, AState);
end;

class function TAtlasProjectRecording.Probe(const AVcs: IAtlasVersionControl; const AFolder: string;
  ANowUtc: TDateTime; out AState: TAtlasProjectVcs): Boolean;
var
  mOutcome: TAtlasVcsOutcome;
  mHead: TAtlasVcsHead;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mCount: Integer;
begin
  AState := TAtlasProjectVcs.Empty;
  Result := False;
  if AVcs = nil then
  begin
    Exit;
  end;
  mOutcome := AVcs.Head(mHead);
  if (mOutcome = TAtlasVcsOutcome.NoWorkingCopy) or (mOutcome = TAtlasVcsOutcome.Disabled) then
  begin
    // Keine Versionsverwaltung: kein Branch, keine Marke, kein Fehler.
    AState.Known := True;
    AState.At := ANowUtc;
    AState.Kind := 'none';
    Exit(True);
  end;
  if mOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  AState.Known := True;
  AState.At := ANowUtc;
  AState.Kind := LowerCase(AtlasVcsKindName(AVcs.Kind));
  AState.Branch := mHead.Branch;
  AState.Tags := TagsAtHead(AVcs);
  AState.Revision := mHead.Revision;
  AState.Ahead := mHead.Ahead;
  AState.Behind := mHead.Behind;
  if AVcs.Changes(mChanges) = TAtlasVcsOutcome.Ok then
  begin
    mCount := 0;
    for mChange in mChanges do
    begin
      if (AFolder = '') or SummaryInFolder(mChange.Path, AFolder) or SummaryInFolder(mChange.OldPath, AFolder) then
      begin
        Inc(mCount);
      end;
    end;
    AState.Changed := mCount;
  end;
  Result := True;
end;

class function TAtlasProjectRecording.QueryRunning(AStartedMs, ANowMs: UInt64): Boolean;
begin
  // Ein Tick vor dem Start (Uhr übergelaufen o. Ä.) zählt als beendet.
  Result := (ANowMs >= AStartedMs) and (ANowMs - AStartedMs < cVcsQueryLimitMs);
end;

class function TAtlasProjectRecording.BuildDurationMs(ADurationMs: Int64): Integer;
begin
  Result := 0;
  if (ADurationMs > 0) and (ADurationMs < MaxInt) then
  begin
    Result := Integer(ADurationMs);
  end;
end;

class function TAtlasProjectRecording.GroupDurationMs(AGroupMs, AProjectMs: Int64): Int64;
begin
  Result := AGroupMs;
  if Result <= 0 then
  begin
    Result := AProjectMs;
  end;
end;

class function TAtlasProjectRecording.IsRuleHit(const AProblem: TAtlasProblem): Boolean;
begin
  // Fehlgeschlagene Tests (#69) und uses-Hinweise (#621) sind keine Regeltreffer.
  Result := (AProblem.Code <> '') and not AProblem.IsCompiler and not AProblem.Unnecessary and
    not AProblem.IsUses and     not SameText(AProblem.Source, TAtlasProblemStore.cTestSource);
end;

class function TAtlasProjectRecording.CountRuleHits(AStore: TAtlasProblemStore; const AFolder: string;
  out AHits: Integer): Boolean;
var
  mFileName: string;
  mProblem: TAtlasProblem;
begin
  AHits := 0;
  Result := False;
  if AStore = nil then
  begin
    Exit;
  end;
  for mFileName in AStore.AllFiles do
  begin
    if SummaryInFolder(mFileName, AFolder) then
    begin
      Result := True;
      for mProblem in AStore.ForFile(mFileName) do
      begin
        if IsRuleHit(mProblem) then
        begin
          Inc(AHits);
        end;
      end;
    end;
  end;
end;

class procedure TAtlasProjectRecording.RecordRules(var ASummary: TAtlasProjectSummary; AHits: Integer;
  ANowUtc: TDateTime);
begin
  ASummary.Rules := TAtlasProjectRules.Empty;
  ASummary.Rules.Known := True;
  ASummary.Rules.At := ANowUtc;
  ASummary.Rules.NewHits := AHits;
end;

end.
