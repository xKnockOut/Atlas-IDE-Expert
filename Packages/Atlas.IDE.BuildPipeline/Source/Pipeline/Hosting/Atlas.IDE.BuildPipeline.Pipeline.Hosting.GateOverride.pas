/// <summary>Texte des Dialogs „Build blockiert“ und seiner Vermerke, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Texte des Dialogs „Build blockiert“ und seiner Vermerke (#2639), ohne VCL und Open Tools API: die Befundarten
/// („metric-method-length (2), unused-uses (1)“), der Titel mit Zahl und Quelle, der Vermerk für das Meldungsfenster
/// mit Grund und die Zeile für das Protokoll ohne Grund (er kann Namen enthalten). Den Dialog selbst baut
/// Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverrideDialog; was blockiert war und was der Benutzer wählt, steht in
/// Atlas.IDE.BuildPipeline.Pipeline.GateOverride.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride;

interface

uses
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

type
  TAtlasGateOverrideTexts = class
  public
    /// <summary>Befundarten mit Zahl, durch Komma getrennt; '' ohne.</summary>
    class function KindsText(const AKinds: TArray<TAtlasProjectGateKind>): string; static;
    /// <summary>Titel des Dialogs: „Build blockiert · 3 Befund(e) vor dem Compile“.</summary>
    class function Title(const AAsk: TAtlasGateOverrideAsk): string; static;
    /// <summary>Name der Quelle: Prüfung vor dem Compile, Release-Wächter oder Prüfung von SDK und Bereitstellung.
    /// </summary>
    class function SourceName(ASource: TAtlasGateOverrideSource): string; static;
    /// <summary>Vermerk im Meldungsfenster: „Build Kasse übersteuert (Grund: …)“.</summary>
    class function Note(const AProjectFile, AReason: string): string; static;
    /// <summary>Zeile für das Protokoll (ILogger): ohne den Grund.</summary>
    class function LogLine(const AAsk: TAtlasGateOverrideAsk): string; static;
    /// <summary>Name des Projekts ohne Ordner und Endung.</summary>
    class function ProjectName(const AProjectFile: string): string; static;
    /// <summary>Meldung zum Abbruch; mit der Stufe aus build.gateByBranch nennt sie den Branch. AAsking: Atlas fragt
    /// danach (build.gateOverride), dann fehlt der Hinweis auf den zweiten Build binnen 10 s.</summary>
    class function BlockedText(ASource: TAtlasGateOverrideSource; const ALevel: TAtlasGateLevel;
      AAsking: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Uris,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  cTitles: array[TAtlasGateOverrideSource] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.OverrideTitleGate, TAtlasBuildPipelineTextId.OverrideTitleRelease,
    TAtlasBuildPipelineTextId.OverrideTitleDelivery);
  cSourceNames: array[TAtlasGateOverrideSource] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.OverrideSourceGate, TAtlasBuildPipelineTextId.OverrideSourceRelease,
    TAtlasBuildPipelineTextId.OverrideSourceDelivery);

type
  TBlockedIds = array[Boolean, Boolean] of TAtlasBuildPipelineTextId;

const
  // [Frage?, Branch?]
  cBlockedIds: array[TAtlasGateOverrideSource] of TBlockedIds = (
    ((TAtlasBuildPipelineTextId.GateBlocked, TAtlasBuildPipelineTextId.GateBlockedByBranch),
     (TAtlasBuildPipelineTextId.GateBlockedShort, TAtlasBuildPipelineTextId.GateBlockedShortByBranch)),
    ((TAtlasBuildPipelineTextId.ReleaseBlocked, TAtlasBuildPipelineTextId.ReleaseBlockedByBranch),
     (TAtlasBuildPipelineTextId.ReleaseBlockedShort, TAtlasBuildPipelineTextId.ReleaseBlockedShortByBranch)),
    ((TAtlasBuildPipelineTextId.DeliveryBlocked, TAtlasBuildPipelineTextId.DeliveryBlockedByBranch),
     (TAtlasBuildPipelineTextId.DeliveryBlockedShort, TAtlasBuildPipelineTextId.DeliveryBlockedShortByBranch)));

class function TAtlasGateOverrideTexts.KindsText(const AKinds: TArray<TAtlasProjectGateKind>): string;
var
  mKind: TAtlasProjectGateKind;
begin
  Result := '';
  for mKind in AKinds do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Format('%s (%d)', [mKind.Rule, mKind.Count]);
  end;
end;

class function TAtlasGateOverrideTexts.Title(const AAsk: TAtlasGateOverrideAsk): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(cTitles[AAsk.Source], [AAsk.Count]);
end;

class function TAtlasGateOverrideTexts.SourceName(ASource: TAtlasGateOverrideSource): string;
begin
  Result := TAtlasBuildPipelineTexts.Text(cSourceNames[ASource]);
end;

class function TAtlasGateOverrideTexts.ProjectName(const AProjectFile: string): string;
begin
  Result := ChangeFileExt(TTextUris.FileNameOf(AProjectFile), '');
end;

class function TAtlasGateOverrideTexts.Note(const AProjectFile, AReason: string): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.OverrideNote, [ProjectName(AProjectFile),
    AReason]);
end;

class function TAtlasGateOverrideTexts.BlockedText(ASource: TAtlasGateOverrideSource;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
var
  mId: TAtlasBuildPipelineTextId;
begin
  mId := cBlockedIds[ASource, AAsking, ALevel.ByBranch];
  if ALevel.ByBranch then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(mId, [ALevel.Branch]);
  end
  else
  begin
    Result := TAtlasBuildPipelineTexts.Text(mId);
  end;
end;

class function TAtlasGateOverrideTexts.LogLine(const AAsk: TAtlasGateOverrideAsk): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.OverrideLog, [ProjectName(AAsk.Project.FileName),
    SourceName(AAsk.Source), AAsk.Count]);
end;

end.
