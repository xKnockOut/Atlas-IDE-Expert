/// <summary>„Größe der exe nach Units“ in der IDE: Map-Datei vom Server auswerten lassen, Dialog auf Befehl, eine
/// Meldung nach dem Build.</summary>
/// <remarks>
/// „Größe der exe nach Units“ (#559) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): aktives Projekt mit Konfiguration und Plattform
///   bestimmen, den Server über atlas.server.exeSize im Hintergrund die Map-Datei auswerten lassen und danach den
///   modalen Dialog (Atlas.IDE.Build.ExeSize.Hosting.Dialog) zeigen, mit den Änderungen gegenüber dem letzten Build.
/// - AfterBuild (nach einem erfolgreichen Build des Benutzers, build.analyzeExeSize): derselbe Lauf, aber nur eine
///   Zeile in der Meldungsansicht mit der größten Zunahme, kein Dialog; ohne detaillierte Map-Datei ein Hinweis, je
///   Projekt und Sitzung einmal.
/// - Der Stand des letzten Builds je Projekt, Konfiguration und Plattform liegt nur im Speicher dieser Sitzung.
/// - Eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg. Dienste reicht die Shell herein und nimmt
///   sie beim Abmelden zurück (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ExeSize.Hosting.Service;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.ExeSize.Contract;

type
  TAtlasIdeExeSize = class
  private type
    /// <summary>Stand des letzten Builds und der davor; verglichen wird mit dem davor, sobald sich die Größen
    /// geändert haben.</summary>
    TSnapshot = record
      Latest: TAtlasExeSizeReport;
      Previous: TAtlasExeSizeReport;
      HasLatest: Boolean;
      HasPrevious: Boolean;
    end;
  private class var
    FServices: TAtlasExeSizeServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
    FSnapshots: TDictionary<string, TSnapshot>;
    /// <summary>Projekte, für die der Hinweis zur Map-Datei schon kam.</summary>
    FHinted: TDictionary<string, Boolean>;
  private
    /// <summary>Schlüssel des Berichts aus Projekt, Konfiguration und Plattform.</summary>
    class function KeyOf(const AReport: TAtlasExeSizeReport): string; static;
    /// <summary>Fragt den Server nach den Größen für Projekt, Konfiguration und Plattform; mit AShowDialog zeigt die
    /// Antwort den Dialog.</summary>
    class procedure Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean); static;
    /// <summary>Übernimmt die Antwort zur Anfrage ARequest, wenn sie noch gilt: merkt sie und zeigt den Dialog oder
    /// meldet die größte Zunahme.</summary>
    class procedure AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string); static;
    class function Remember(const AReport: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>; static;
    /// <summary>Zeigt den modalen Dialog mit Bericht und Änderungen.</summary>
    class procedure ShowDialog(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>); static;
    /// <summary>Meldet nach dem Build die größte Zunahme; ohne detaillierte Map-Datei einmal je Ziel den
    /// Hinweis.</summary>
    class procedure Announce(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>); static;
    /// <summary>Gibt AText als Meldung aus, wenn er nicht leer ist.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    class procedure Finish(const AText: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices und legt die Merklisten an.</summary>
    class procedure Install(const AServices: TAtlasExeSizeServices); static;
    /// <summary>Vergisst die Dienste und gibt die Merklisten frei; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Größe der exe des aktiven Projekts auswerten und den Dialog zeigen.</summary>
    class procedure Execute; static;
    /// <summary>Nach einem erfolgreichen Build von AProject: auswerten und eine Zeile melden.</summary>
    class procedure AfterBuild(const AProject, AConfig, APlatform: string); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.ExeSize.Hosting.Dialog,
  Atlas.IDE.Build.ExeSize.Hosting.Texts;

const
  cCommand = 'atlas.server.exeSize';
  /// <summary>Der Server liest die Map-Datei und die Stückliste; das geht in Sekunden. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 60000;

{ TAtlasIdeExeSize }

class procedure TAtlasIdeExeSize.Install(const AServices: TAtlasExeSizeServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
  FSnapshots := TDictionary<string, TSnapshot>.Create;
  FHinted := TDictionary<string, Boolean>.Create;
end;

class procedure TAtlasIdeExeSize.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasExeSizeServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
  FreeAndNil(FSnapshots);
  FreeAndNil(FHinted);
end;

class procedure TAtlasIdeExeSize.Say(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if (AText <> '') and Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

class procedure TAtlasIdeExeSize.Finish(const AText: string);
begin
  FBusy := False;
  Say(AText);
end;

class function TAtlasIdeExeSize.KeyOf(const AReport: TAtlasExeSizeReport): string;
begin
  Result := LowerCase(AReport.Project + '|' + AReport.Config + '|' + AReport.Platform);
end;

class procedure TAtlasIdeExeSize.Execute;
var
  mProject, mConfig, mPlatform: string;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Target) then
  begin
    FServices.Target(mProject, mConfig, mPlatform);
  end;
  if mProject = '' then
  begin
    Finish(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NoProject));
    Exit;
  end;
  Ask(mProject, mConfig, mPlatform, True);
end;

class procedure TAtlasIdeExeSize.AfterBuild(const AProject, AConfig, APlatform: string);
begin
  if not FInstalled or FBusy or (AProject = '') then
  begin
    Exit;
  end;
  Ask(AProject, AConfig, APlatform, False);
end;

class procedure TAtlasIdeExeSize.Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
var
  mRequest: Integer;
begin
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not (Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, AConfig, APlatform), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        AnswerArrived(mRequest, AShowDialog, AAnswer);
      end)) then
  begin
    Finish(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NoServer));
  end;
end;

/// <summary>Merkt sich den Stand; liefert die Änderungen gegenüber dem Build davor. Derselbe Build (gleiche Größen)
/// schiebt den Stand nicht weiter, sonst verglichen ein zweiter Aufruf mit sich selbst.</summary>
class function TAtlasIdeExeSize.Remember(const AReport: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>;
var
  mSnapshot: TSnapshot;
  mKey: string;
begin
  Result := nil;
  if (AReport.State <> 'ok') or (FSnapshots = nil) or not Assigned(FServices.Logic.Compare) then
  begin
    Exit;
  end;
  mKey := KeyOf(AReport);
  if not FSnapshots.TryGetValue(mKey, mSnapshot) then
  begin
    mSnapshot := Default(TSnapshot);
  end;
  if mSnapshot.HasLatest and not FServices.Logic.Same(mSnapshot.Latest, AReport) then
  begin
    mSnapshot.Previous := mSnapshot.Latest;
    mSnapshot.HasPrevious := True;
  end;
  mSnapshot.Latest := AReport;
  mSnapshot.HasLatest := True;
  FSnapshots.AddOrSetValue(mKey, mSnapshot);
  if mSnapshot.HasPrevious then
  begin
    Result := FServices.Logic.Compare(mSnapshot.Previous, AReport);
  end;
end;

class procedure TAtlasIdeExeSize.Announce(const AReport: TAtlasExeSizeReport;
  const AChanges: TArray<TAtlasExeSizeChange>);
var
  mKey: string;
begin
  if AReport.State <> 'ok' then
  begin
    // Einmal je Projekt und Sitzung; wer die Map-Datei nicht will, wird nicht bei jedem Build erinnert.
    mKey := KeyOf(AReport);
    if (FHinted <> nil) and not FHinted.ContainsKey(mKey) then
    begin
      FHinted.Add(mKey, True);
      Finish(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.AfterBuildNoMap));
    end
    else
    begin
      Finish('');
    end;
  end
  else if (Length(AChanges) > 0) and (AChanges[0].Now > AChanges[0].Before) then
  begin
    Finish(TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.AfterBuild, [FServices.Logic.SizeText(AReport.Total),
      AChanges[0].Name, FServices.Logic.DeltaText(AChanges[0].Now - AChanges[0].Before)]));
  end
  else if Length(AChanges) > 0 then
  begin
    Finish(TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.AfterBuildNoChange,
      [FServices.Logic.SizeText(AReport.Total)]));
  end
  else if Length(AReport.Units) > 0 then
  begin
    Finish(TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.AfterBuildFirst, [FServices.Logic.SizeText(AReport.Total),
      Length(AReport.Units), AReport.Units[0].Name]));
  end
  else
  begin
    Finish('');
  end;
end;

class procedure TAtlasIdeExeSize.AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
var
  mReport: TAtlasExeSizeReport;
  mChanges: TArray<TAtlasExeSizeChange>;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if not FServices.Logic.Read(AAnswer, mReport) then
  begin
    Finish(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NoAnswer));
    Exit;
  end;
  mChanges := Remember(mReport);
  if not AShowDialog then
  begin
    Announce(mReport, mChanges);
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(mReport, mChanges);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class procedure TAtlasIdeExeSize.ShowDialog(const AReport: TAtlasExeSizeReport;
  const AChanges: TArray<TAtlasExeSizeChange>);
var
  mDialog: TAtlasExeSizeDialog;
begin
  mDialog := TAtlasExeSizeDialog.CreateDialog(nil, AReport, AChanges, FServices.Logic,
    FServices.Logic.ListText(AReport, AChanges));
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
    FBusy := False;
  end;
end;

end.
