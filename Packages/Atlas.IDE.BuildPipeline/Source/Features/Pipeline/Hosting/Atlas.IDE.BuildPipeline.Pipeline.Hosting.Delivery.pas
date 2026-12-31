/// <summary>Prüfung von SDK und Bereitstellung in der IDE: liest ein, was die IDE weiß; entschieden wird in der
/// Logik.</summary>
/// <remarks>
/// Prüfung von SDK und Bereitstellung in der IDE (#2659); Entscheidung und Prüfungen in
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery.
/// - SDK: Auskunft der IDE über die Plattform-SDKs (PlatformAPI, IOTAPlatformSDKServices): wie viele eingerichtet sind,
///   welches für die Plattform als Standard gilt und ob dessen Stammordner (GetSystemRoot) besteht. Die Schnittstelle
///   ist in der Starter-Edition und in älteren IDEs nicht oder anders belegt; dann weiß die Prüfung nichts (Known =
///   False) und meldet nichts. Die Namen der Aufrufe sind nur in der laufenden IDE zu belegen (Handtest).
/// - Bereitstellung: die Dateien des Deployment Managers aus der .dproj auf der Platte (Atlas.IDE.BuildPipeline.
///   Pipeline.Hosting.DeliveryProject); die Deployment-Schnittstelle der IDE ist nicht gesichert. Nicht gespeicherte
///   Änderungen im Deployment Manager sieht die Prüfung erst nach dem Speichern.
/// - Meldungen: Atlas-Gruppe des Meldungsfensters, eine Kopfzeile, je Befund eine Zeile „[Regel-ID] Text mit Hinweis,
///   wo es zu ändern ist“; Fundstellen im Quelltext mit Datei und Zeile (Doppelklick springt hin). Bei block bricht
///   TAtlasIdeCompileEvents den Build ab und schreibt den Grund dazu. Den Teilnehmer setzt die Shell zusammen
///   (Atlas.IDE.BuildPipeline.Shell.Delivery). Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Delivery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
  TAtlasIdeDelivery = class
  public const
    cMessageGroup = 'Atlas';
  public
    /// <summary>Was die IDE über das SDK von APlatform sagt; Known = False, wenn sie keine Auskunft gibt. Needed bleibt
    /// leer: ob die Plattform ein SDK braucht, entscheidet die Logik (die Shell setzt es).</summary>
    class function ReadSdk(const APlatform: string): TAtlasDeliverySdk; static;
    /// <summary>Lokale Namen der Dateien, die die .dproj AProjectFile für AConfiguration und APlatform bereitstellt;
    /// False ohne lesbare Datei oder ohne Abschnitt Deployment.</summary>
    class function ReadDeployed(const AProjectFile, AConfiguration, APlatform: string;
      out ADeployed: TArray<string>): Boolean; static;
    /// <summary>Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch. AAsking: Atlas fragt nach
    /// dem Abbruch (#2639), die Meldung nennt dann nicht das Übergehen binnen 10 s.</summary>
    class function Report(const AProject: TAtlasCompileProject; const AInfo: TAtlasDeliveryRunInfo;
      const ALevel: TAtlasGateLevel; AAsking: Boolean): string; static;
  end;

implementation

uses
  ToolsAPI,
  PlatformAPI,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryProject,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryTexts;

{ TAtlasIdeDelivery }

class function TAtlasIdeDelivery.ReadSdk(const APlatform: string): TAtlasDeliverySdk;
var
  mServices: IOTAPlatformSDKServices;
  mDefault: IOTAPlatformSDK;
begin
  Result := Default(TAtlasDeliverySdk);
  if (APlatform = '') or not Supports(BorlandIDEServices, IOTAPlatformSDKServices, mServices) then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.Present := mServices.GetPlatformSDKCount(APlatform) > 0;
  mDefault := mServices.GetDefaultForPlatform(APlatform);
  Result.Assigned := mDefault <> nil;
  if mDefault = nil then
  begin
    Exit;
  end;
  Result.Profile := mDefault.GetName;
  // Der Stammordner des SDKs (Sysroot): ohne ihn baut der Linker nichts. Weitere Pfade liefert die Schnittstelle nur
  // veraltet (GetPaths).
  if (mDefault.GetSystemRoot <> '') and not DirectoryExists(mDefault.GetSystemRoot) then
  begin
    Result.MissingPaths := [mDefault.GetSystemRoot];
  end;
end;

class function TAtlasIdeDelivery.ReadDeployed(const AProjectFile, AConfiguration, APlatform: string;
  out ADeployed: TArray<string>): Boolean;
var
  mBytes: TBytes;
begin
  ADeployed := nil;
  Result := TAtlasTextFile.TryReadAllBytes(AProjectFile, mBytes) and
    TAtlasIdeDeliveryProject.Deployed(TAtlasTextFile.Decode(mBytes).Text, AConfiguration, APlatform, ADeployed);
end;

/// <summary>Befunde in der Meldungsansicht; ohne Befund nichts.</summary>
procedure ShowFindings(const AProject: TAtlasCompileProject; const AInfo: TAtlasDeliveryRunInfo;
  const ALevel: TAtlasGateLevel; AAsking: Boolean);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mLineRef: Pointer;
  mFinding: TAtlasDeliveryFinding;
  mText: string;
begin
  if (Length(AInfo.Findings) = 0) or not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mGroup := TAtlasIdeMessages.Group(mMessages, TAtlasIdeDelivery.cMessageGroup);
  mMessages.AddTitleMessage(TAtlasDeliveryTexts.Headline(AInfo, AProject.FileName, AProject.Configuration, ALevel),
    mGroup);
  for mFinding in AInfo.Findings do
  begin
    mText := TAtlasDeliveryTexts.FindingText(mFinding, AProject.Configuration);
    if (mFinding.FileName <> '') and (mFinding.Line > 0) then
    begin
      mMessages.AddToolMessage(mFinding.FileName, mText, TAtlasIdeDelivery.cMessageGroup, mFinding.Line, 1, nil,
        mLineRef, mGroup);
    end
    else
    begin
      mMessages.AddTitleMessage('  ' + mText, mGroup);
    end;
  end;
  case AInfo.Outcome of
    TAtlasDeliveryOutcome.Blocked:
      mMessages.AddTitleMessage(TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Delivery, ALevel,
        AAsking), mGroup);
    TAtlasDeliveryOutcome.Overridden:
      mMessages.AddTitleMessage(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.DeliveryOverridden), mGroup);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
  mMessages.ShowMessageView(mGroup);
end;

class function TAtlasIdeDelivery.Report(const AProject: TAtlasCompileProject; const AInfo: TAtlasDeliveryRunInfo;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
begin
  Result := '';
  if AInfo.Outcome = TAtlasDeliveryOutcome.Blocked then
  begin
    Result := TAtlasDeliveryTexts.BlockReason(Length(AInfo.Findings));
  end;
  ShowFindings(AProject, AInfo, ALevel, AAsking);
end;

end.
