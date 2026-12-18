/// <summary>Vergleich eines Builds mit dem letzten erfolgreichen derselben Konfiguration und Plattform, ohne IDE und
/// Dateisystem.</summary>
/// <remarks>
/// Vergleich eines Builds mit dem letzten erfolgreichen derselben Konfiguration und Plattform (#2637), ohne IDE und
/// Dateisystem: Die Shell liest den gemerkten Stand aus der Projektzusammenfassung und die Größe der Ausgabe, hier wird
/// entschieden, was neu ist, was wegfiel und was ab der Schwelle auffällt (Contract.Compare). Formuliert und ausgegeben
/// wird in Hosting.Compare und Hosting.Summary.
/// - Meldungen: nur build gegen build (make meldet nur die neu übersetzten Units); verglichen werden Warnungen und
///   Hinweise über einen Schlüssel aus Art, Code, Dateiname und Text, nicht über die Zeile.
/// - Dauer: gegen den letzten Stand gleicher Art (make oder build).
/// - Größe: gegen den neuesten Stand gleicher Konfiguration, Plattform und Dateiname der Ausgabe.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Compare;

{$SCOPEDENUMS ON}

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare;

type
  /// <summary>Schwellen in Prozent, ab denen eine Zunahme auffällt (Einstellungen build.summary.*).</summary>
  TAtlasCompareLimits = record
    SizePercent: Integer;
    DurationPercent: Integer;
  end;

  /// <summary>Der Build, der gerade fertig ist.</summary>
  TAtlasCompareCurrent = record
    Configuration: string;
    Platform: string;
    /// <summary>make oder build (TAtlasBuildCompare.KindOf); '' = nicht vergleichbar.</summary>
    Kind: string;
    /// <summary>Dauer des Compiles in ms; 0 = unbekannt.</summary>
    DurationMs: Int64;
    /// <summary>Dateiname der Ausgabe ohne Pfad und ihre Größe; '' und 0 = unbekannt.</summary>
    OutputName: string;
    OutputBytes: Int64;
    Messages: TArray<TAtlasCompilerMessage>;
  end;

  TAtlasBuildCompare = record
  public const
    cKindMake = 'make';
    cKindBuild = 'build';
  strict private
    /// <summary>Neue und weggefallene Meldungen gegenüber AReference; ohne Vergleich, wenn der gemerkte Stand
    /// abgeschnitten ist.</summary>
    class procedure CompareMessages(const AReference: TAtlasProjectBuildReference; const ACurrent: TAtlasCompareCurrent;
      var AView: TAtlasCompareView); static;
    /// <summary>Meldungen aus AMessages, deren Schlüssel nicht in ABefore steht, je Schlüssel einmal in AView
    /// eintragen.</summary>
    class procedure AddNewMessages(const AMessages: TArray<TAtlasCompilerMessage>;
      const ABefore: TDictionary<string, Boolean>; var AView: TAtlasCompareView); static;
    /// <summary>Zählt die Schlüssel aus ABefore, die in ANow fehlen, nach Warnungen und Hinweisen in AView.</summary>
    class procedure CountGone(const ABefore, ANow: TDictionary<string, Boolean>; var AView: TAtlasCompareView);
      static;
    /// <summary>Menge der Schlüssel AKeys; der Aufrufer gibt sie frei.</summary>
    class function KeySet(const AKeys: TArray<string>): TDictionary<string, Boolean>; static;
    /// <summary>Gehört AReference zur selben Ausgabe (Konfiguration, Plattform, Dateiname) und kennt ihre
    /// Größe?</summary>
    class function SameOutput(const AReference: TAtlasProjectBuildReference;
      const ACurrent: TAtlasCompareCurrent): Boolean; static;
    /// <summary>Dauer mit der von AReference vergleichen (nur wenn beide bekannt sind) und ab der Schwelle
    /// hervorheben.</summary>
    class procedure CompareDuration(const AReference: TAtlasProjectBuildReference;
      const ACurrent: TAtlasCompareCurrent; const ALimits: TAtlasCompareLimits; var AView: TAtlasCompareView); static;
    /// <summary>Größe der Ausgabe mit dem jüngsten Stand derselben Ausgabe vergleichen und ab der Schwelle
    /// hervorheben.</summary>
    class procedure CompareSize(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
      const ALimits: TAtlasCompareLimits; var AView: TAtlasCompareView); static;
    /// <summary>Jüngster gemerkter Stand derselben Ausgabe wie ACurrent; False, wenn es keinen gibt.</summary>
    class function NewestWithOutput(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
      out AReference: TAtlasProjectBuildReference): Boolean; static;
    /// <summary>Schlüssel der Meldungen ohne leere und ohne doppelte, in der Reihenfolge des ersten
    /// Auftretens.</summary>
    class function UniqueKeys(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>; static;
  public
    /// <summary>make oder build; '' für alles andere (Prüfen, Aufräumen, Linken, einzelne Unit).</summary>
    class function KindOf(AKind: TAtlasCompileKind): string; static;
    /// <summary>Schlüssel einer Warnung oder eines Hinweises: Art, Code, Dateiname ohne Ordner (klein) und Text;
    /// Zeile und Spalte zählen nicht, damit verschobener Code nichts Neues ist. Fehler und Infos haben keinen
    /// ('').</summary>
    class function KeyOf(const AMessage: TAtlasCompilerMessage): string; static;
    /// <summary>Ist ANow gegenüber ABefore um mindestens APercent Prozent gestiegen? Nie ohne Vorher-Wert und nie bei
    /// Abnahme.</summary>
    class function Hot(ANow, ABefore: Int64; APercent: Integer): Boolean; static;
    /// <summary>Was die Zusammenfassung gegenüber dem gemerkten Stand zeigt.</summary>
    class function View(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
      const ALimits: TAtlasCompareLimits): TAtlasCompareView; static;
    /// <summary>Der Stand zum Merken nach einem erfolgreichen Build; Meldungsschlüssel nur bei build.</summary>
    class function Reference(const ACurrent: TAtlasCompareCurrent; AAt: TDateTime): TAtlasProjectBuildReference;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Uris;

const
  cPercentBase = 100;
  cSeparator = '|';
  cKeyWarning = 'W';
  cKeyHint = 'H';

{ TAtlasBuildCompare }

class function TAtlasBuildCompare.KindOf(AKind: TAtlasCompileKind): string;
begin
  case AKind of
    TAtlasCompileKind.Make:
    begin
      Result := cKindMake;
    end;
    TAtlasCompileKind.Build:
    begin
      Result := cKindBuild;
    end;
  else
    Result := '';
  end;
end;

class function TAtlasBuildCompare.KeyOf(const AMessage: TAtlasCompilerMessage): string;
begin
  case AMessage.Severity of
    TAtlasCompilerSeverity.Warning:
    begin
      Result := cKeyWarning;
    end;
    TAtlasCompilerSeverity.Hint:
    begin
      Result := cKeyHint;
    end;
  else
    Result := '';
  end;
  if Result <> '' then
  begin
    Result := Result + cSeparator + AMessage.Code + cSeparator + LowerCase(TTextUris.FileNameOf(
      AMessage.FileName)) + cSeparator + AMessage.Text;
  end;
end;

class function TAtlasBuildCompare.Hot(ANow, ABefore: Int64; APercent: Integer): Boolean;
begin
  Result := (ABefore > 0) and (ANow * cPercentBase >= ABefore * (cPercentBase + APercent));
end;

class function TAtlasBuildCompare.UniqueKeys(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mMessage: TAtlasCompilerMessage;
  mKey: string;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMessage in AMessages do
    begin
      mKey := KeyOf(mMessage);
      if (mKey <> '') and not mSeen.ContainsKey(mKey) then
      begin
        mSeen.Add(mKey, True);
        Result := Result + [mKey];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TAtlasBuildCompare.KeySet(const AKeys: TArray<string>): TDictionary<string, Boolean>;
var
  mKey: string;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mKey in AKeys do
  begin
    Result.AddOrSetValue(mKey, True);
  end;
end;

class procedure TAtlasBuildCompare.AddNewMessages(const AMessages: TArray<TAtlasCompilerMessage>;
  const ABefore: TDictionary<string, Boolean>; var AView: TAtlasCompareView);
var
  mSeen: TDictionary<string, Boolean>;
  mMessage: TAtlasCompilerMessage;
  mKey: string;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMessage in AMessages do
    begin
      mKey := KeyOf(mMessage);
      if (mKey = '') or mSeen.ContainsKey(mKey) then
      begin
        Continue;
      end;
      mSeen.Add(mKey, True);
      if not ABefore.ContainsKey(mKey) then
      begin
        Inc(AView.NewTotal);
        if Length(AView.NewMessages) < TAtlasCompareView.cMaxNewLines then
        begin
          AView.NewMessages := AView.NewMessages + [mMessage];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class procedure TAtlasBuildCompare.CountGone(const ABefore, ANow: TDictionary<string, Boolean>;
  var AView: TAtlasCompareView);
var
  mKey: string;
begin
  for mKey in ABefore.Keys do
  begin
    if ANow.ContainsKey(mKey) then
    begin
      Continue;
    end;
    if mKey.StartsWith(cKeyWarning + cSeparator) then
    begin
      Inc(AView.GoneWarnings);
    end
    else
    begin
      Inc(AView.GoneHints);
    end;
  end;
end;

class procedure TAtlasBuildCompare.CompareMessages(const AReference: TAtlasProjectBuildReference;
  const ACurrent: TAtlasCompareCurrent; var AView: TAtlasCompareView);
var
  mBefore, mNow: TDictionary<string, Boolean>;
begin
  // Ein abgeschnittener Stand täuscht neue Meldungen vor.
  if Length(AReference.Messages) >= TAtlasProjectBuild.cMaxMessages then
  begin
    Exit;
  end;
  AView.MessagesCompared := True;
  mBefore := KeySet(AReference.Messages);
  mNow := KeySet(UniqueKeys(ACurrent.Messages));
  try
    AddNewMessages(ACurrent.Messages, mBefore, AView);
    CountGone(mBefore, mNow, AView);
  finally
    mNow.Free;
    mBefore.Free;
  end;
end;

class procedure TAtlasBuildCompare.CompareDuration(const AReference: TAtlasProjectBuildReference;
  const ACurrent: TAtlasCompareCurrent; const ALimits: TAtlasCompareLimits; var AView: TAtlasCompareView);
begin
  if (ACurrent.DurationMs > 0) and (AReference.DurationMs > 0) then
  begin
    AView.DurationKnown := True;
    AView.DurationMs := ACurrent.DurationMs;
    AView.BeforeMs := AReference.DurationMs;
    AView.DurationHot := Hot(ACurrent.DurationMs, AReference.DurationMs, ALimits.DurationPercent);
  end;
end;

class function TAtlasBuildCompare.SameOutput(const AReference: TAtlasProjectBuildReference;
  const ACurrent: TAtlasCompareCurrent): Boolean;
begin
  Result := SameText(AReference.Configuration, ACurrent.Configuration) and SameText(AReference.Platform,
    ACurrent.Platform) and SameText(AReference.OutputName, ACurrent.OutputName) and (AReference.OutputBytes > 0);
end;

class function TAtlasBuildCompare.NewestWithOutput(const ABuild: TAtlasProjectBuild;
  const ACurrent: TAtlasCompareCurrent; out AReference: TAtlasProjectBuildReference): Boolean;
var
  mReference: TAtlasProjectBuildReference;
begin
  AReference := Default(TAtlasProjectBuildReference);
  Result := False;
  for mReference in ABuild.References do
  begin
    if SameOutput(mReference, ACurrent) and (not Result or (mReference.At > AReference.At)) then
    begin
      AReference := mReference;
      Result := True;
    end;
  end;
end;

class procedure TAtlasBuildCompare.CompareSize(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
  const ALimits: TAtlasCompareLimits; var AView: TAtlasCompareView);
var
  mReference: TAtlasProjectBuildReference;
begin
  if (ACurrent.OutputName <> '') and (ACurrent.OutputBytes > 0) and NewestWithOutput(ABuild, ACurrent,
    mReference) then
  begin
    AView.SizeKnown := True;
    AView.OutputName := ACurrent.OutputName;
    AView.SizeBytes := ACurrent.OutputBytes;
    AView.BeforeBytes := mReference.OutputBytes;
    AView.SizeHot := Hot(ACurrent.OutputBytes, mReference.OutputBytes, ALimits.SizePercent);
  end;
end;

class function TAtlasBuildCompare.View(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
  const ALimits: TAtlasCompareLimits): TAtlasCompareView;
var
  mSame: TAtlasProjectBuildReference;
begin
  Result := Default(TAtlasCompareView);
  if ACurrent.Kind = '' then
  begin
    Exit;
  end;
  if ABuild.ReferenceOf(ACurrent.Configuration, ACurrent.Platform, ACurrent.Kind, mSame) then
  begin
    CompareDuration(mSame, ACurrent, ALimits, Result);
    if SameText(ACurrent.Kind, cKindBuild) then
    begin
      CompareMessages(mSame, ACurrent, Result);
    end;
  end;
  CompareSize(ABuild, ACurrent, ALimits, Result);
  Result.Shown := Result.MessagesCompared or Result.DurationKnown or Result.SizeKnown;
end;

class function TAtlasBuildCompare.Reference(const ACurrent: TAtlasCompareCurrent;
  AAt: TDateTime): TAtlasProjectBuildReference;
begin
  Result := Default(TAtlasProjectBuildReference);
  Result.Configuration := ACurrent.Configuration;
  Result.Platform := ACurrent.Platform;
  Result.Kind := ACurrent.Kind;
  Result.At := AAt;
  if (ACurrent.DurationMs > 0) and (ACurrent.DurationMs <= High(Integer)) then
  begin
    Result.DurationMs := Integer(ACurrent.DurationMs);
  end;
  Result.OutputName := ACurrent.OutputName;
  if ACurrent.OutputBytes > 0 then
  begin
    Result.OutputBytes := ACurrent.OutputBytes;
  end;
  if SameText(ACurrent.Kind, cKindBuild) then
  begin
    Result.Messages := UniqueKeys(ACurrent.Messages);
  end;
end;

end.
