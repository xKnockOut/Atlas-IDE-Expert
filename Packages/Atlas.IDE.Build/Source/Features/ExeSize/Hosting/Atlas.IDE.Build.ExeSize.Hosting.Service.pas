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
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ExeSize.Contract;

type
  /// <summary>„Größe der exe nach Units“ als Befehl und nach dem Build.</summary>
  IAtlasExeSizeService = interface(IAtlasDialogCommand)
    ['{D82F41B9-3C6E-4A05-B917-5E0C7A64F23D}']
    /// <summary>Nach einem erfolgreichen Build von AProject: auswerten und eine Zeile melden.</summary>
    procedure AfterBuild(const AProject, AConfig, APlatform: string);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasExeSizeService = class(TAtlasDialogFlow, IAtlasExeSizeService)
  private type
    /// <summary>Stand des letzten Builds und der davor; verglichen wird mit dem davor, sobald sich die Größen
    /// geändert haben.</summary>
    TSnapshot = record
      Latest: TAtlasExeSizeReport;
      Previous: TAtlasExeSizeReport;
      HasLatest: Boolean;
      HasPrevious: Boolean;
    end;
  private
    FServices: TAtlasExeSizeServices;
    FSnapshots: TDictionary<string, TSnapshot>;
    /// <summary>Projekte, für die der Hinweis zur Map-Datei schon kam.</summary>
    FHinted: TDictionary<string, Boolean>;
    /// <summary>Schlüssel des Berichts aus Projekt, Konfiguration und Plattform.</summary>
    function KeyOf(const AReport: TAtlasExeSizeReport): string;
    /// <summary>Fragt den Server nach den Größen für Projekt, Konfiguration und Plattform; mit AShowDialog zeigt die
    /// Antwort den Dialog.</summary>
    procedure Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
    /// <summary>Übernimmt die Antwort zur noch gültigen Anfrage ARequest: merkt sie und zeigt den Dialog oder
    /// meldet die größte Zunahme.</summary>
    procedure AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
    function Remember(const AReport: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>;
    /// <summary>Zeigt den modalen Dialog mit Bericht und Änderungen.</summary>
    procedure ShowDialog(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>);
    /// <summary>Meldet nach dem Build die größte Zunahme; ohne detaillierte Map-Datei einmal je Ziel den
    /// Hinweis.</summary>
    procedure Announce(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>);
    /// <summary>Gibt AText als Meldung aus, wenn er nicht leer ist.</summary>
    procedure Say(const AText: string);
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    procedure Finish(const AText: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasExeSizeServices);
    destructor Destroy; override;
    /// <summary>Größe der exe des aktiven Projekts auswerten und den Dialog zeigen.</summary>
    procedure Execute;
    /// <inheritdoc/>
    procedure AfterBuild(const AProject, AConfig, APlatform: string);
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

{ TAtlasExeSizeService }

constructor TAtlasExeSizeService.Create(const AServices: TAtlasExeSizeServices);
begin
  inherited Create;
  FServices := AServices;
  FSnapshots := TDictionary<string, TSnapshot>.Create;
  FHinted := TDictionary<string, Boolean>.Create;
end;

procedure TAtlasExeSizeService.Forget;
begin
  FServices := Default(TAtlasExeSizeServices);
end;

destructor TAtlasExeSizeService.Destroy;
begin
  FSnapshots.Free;
  FHinted.Free;
  inherited;
end;

procedure TAtlasExeSizeService.Say(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if (AText <> '') and Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

procedure TAtlasExeSizeService.Finish(const AText: string);
begin
  Busy := False;
  Say(AText);
end;

function TAtlasExeSizeService.KeyOf(const AReport: TAtlasExeSizeReport): string;
begin
  Result := LowerCase(AReport.Project + '|' + AReport.Config + '|' + AReport.Platform);
end;

procedure TAtlasExeSizeService.Execute;
var
  mProject, mConfig, mPlatform: string;
begin
  if not Ready then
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

procedure TAtlasExeSizeService.AfterBuild(const AProject, AConfig, APlatform: string);
begin
  if not Ready or (AProject = '') then
  begin
    Exit;
  end;
  Ask(AProject, AConfig, APlatform, False);
end;

procedure TAtlasExeSizeService.Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not (Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, AConfig, APlatform), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        if mSelf.IsCurrent(mRequest) then
        begin
          AnswerArrived(mRequest, AShowDialog, AAnswer);
        end;
      end)) then
  begin
    Finish(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NoServer));
  end;
end;

/// <summary>Merkt sich den Stand; liefert die Änderungen gegenüber dem Build davor. Derselbe Build (gleiche Größen)
/// schiebt den Stand nicht weiter, sonst verglichen ein zweiter Aufruf mit sich selbst.</summary>
function TAtlasExeSizeService.Remember(const AReport: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>;
var
  mSnapshot: TSnapshot;
  mKey: string;
begin
  Result := nil;
  if (AReport.State <> 'ok') or (FServices.Logic = nil) then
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

procedure TAtlasExeSizeService.Announce(const AReport: TAtlasExeSizeReport;
  const AChanges: TArray<TAtlasExeSizeChange>);
var
  mKey: string;
begin
  if AReport.State <> 'ok' then
  begin
    // Einmal je Projekt und Sitzung; wer die Map-Datei nicht will, wird nicht bei jedem Build erinnert.
    mKey := KeyOf(AReport);
    if not FHinted.ContainsKey(mKey) then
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

procedure TAtlasExeSizeService.AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mReport: TAtlasExeSizeReport;
  mChanges: TArray<TAtlasExeSizeChange>;
begin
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
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(mReport, mChanges);
      end;
    end);
end;

procedure TAtlasExeSizeService.ShowDialog(const AReport: TAtlasExeSizeReport;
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
    Busy := False;
  end;
end;

end.
