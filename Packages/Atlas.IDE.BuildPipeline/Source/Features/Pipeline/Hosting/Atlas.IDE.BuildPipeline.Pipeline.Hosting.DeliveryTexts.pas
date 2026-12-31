/// <summary>Texte der Prüfung von SDK und Bereitstellung in der Sprache der Oberfläche.</summary>
/// <remarks>
/// Texte der Prüfung von SDK und Bereitstellung (#2659) in der Sprache der Oberfläche, ohne Open Tools API: Zeile je
/// Befund mit Regel-ID und Hinweis, wo es zu ändern ist, Kopfzeile und Grund für den Abbruch. Der Schritt der
/// Schrittübersicht steht in Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps. Die Ausgabe ins Meldungsfenster liegt in
/// Atlas.IDE.BuildPipeline.Pipeline.Hosting.Delivery.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryTexts;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
  TAtlasDeliveryTexts = class
  public
    /// <summary>Name der Herkunft einer Datei: external, LoadLibrary, FireDAC-Treiber, deployment.required.</summary>
    class function OriginName(AOrigin: TAtlasDeliveryOrigin): string; static;
    /// <summary>Zeile eines Befunds: „[delivery-files] sqlite3.dll (external) fehlt in der Bereitstellung …“.
    /// AConfiguration nennt die Konfiguration des Builds.</summary>
    class function FindingText(const AFinding: TAtlasDeliveryFinding; const AConfiguration: string): string; static;
    /// <summary>Kopfzeile: „SDK-Prüfung: 2 Befund(e) in Kasse.dproj (Release, Linux64):“; mit der Stufe aus
    /// build.gateByBranch (#2634) mit Branch.</summary>
    class function Headline(const AInfo: TAtlasDeliveryRunInfo; const AProjectFile, AConfiguration: string;
      const ALevel: TAtlasGateLevel): string; static;
    /// <summary>Grund für den Abbruch: „2 Befund(e) der Prüfung von SDK und Bereitstellung“.</summary>
    class function BlockReason(AFindingCount: Integer): string; static;
  end;

implementation

uses
  Atlas.Text.Uris,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  cOriginIds: array[TAtlasDeliveryOrigin] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.DeliveryOriginExternal, TAtlasBuildPipelineTextId.DeliveryOriginLoad,
    TAtlasBuildPipelineTextId.DeliveryOriginDriver, TAtlasBuildPipelineTextId.DeliveryOriginRequired);
  cFindingsIds: array[TAtlasDeliveryPart] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.DeliverySdkFindings, TAtlasBuildPipelineTextId.DeliveryFilesFindings);

class function TAtlasDeliveryTexts.OriginName(AOrigin: TAtlasDeliveryOrigin): string;
begin
  Result := TAtlasBuildPipelineTexts.Text(cOriginIds[AOrigin]);
end;

class function TAtlasDeliveryTexts.FindingText(const AFinding: TAtlasDeliveryFinding;
  const AConfiguration: string): string;
begin
  case AFinding.Issue of
    TAtlasDeliveryIssue.SdkMissing:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryIssueSdkMissing, [AFinding.Platform]);
    TAtlasDeliveryIssue.SdkNotAssigned:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryIssueSdkNotAssigned,
        [AFinding.Platform]);
    TAtlasDeliveryIssue.SdkPathMissing:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryIssueSdkPath,
        [AFinding.Value, AFinding.Profile, AFinding.Platform]);
    TAtlasDeliveryIssue.NotDeployed:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryIssueNotDeployed,
        [AFinding.Value, OriginName(AFinding.Origin), AConfiguration, AFinding.Platform]);
  else
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryIssueNotInOutput,
      [AFinding.Value, OriginName(AFinding.Origin), AConfiguration, AFinding.Platform, AFinding.Folder]);
  end;
  Result := '[' + AFinding.Rule + '] ' + Result;
end;

class function TAtlasDeliveryTexts.Headline(const AInfo: TAtlasDeliveryRunInfo; const AProjectFile,
  AConfiguration: string; const ALevel: TAtlasGateLevel): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(cFindingsIds[AInfo.Part], [Length(AInfo.Findings),
    TTextUris.FileNameOf(AProjectFile), AConfiguration, AInfo.Platform]) + TAtlasBuildPipelineTexts.Origin(ALevel);
end;

class function TAtlasDeliveryTexts.BlockReason(AFindingCount: Integer): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.DeliveryBlockReason, [AFindingCount]);
end;

end.
