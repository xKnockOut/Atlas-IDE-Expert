/// <summary>Dialog „Leckprüfung einrichten …“ ohne VCL: Zeilen des Stands, Varianten, Vorauswahl und Folgen der
/// Wahl.</summary>
/// <remarks>
/// Dialog „Leckprüfung einrichten …“ (#1880) ohne VCL (#3990): Zeilen des Stands, Beschriftung der Varianten,
/// Hinweis zum Herunterladen, Vorauswahl und was aus den angehakten Varianten folgt. Der Dialog
/// (Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog) liest nur seine Auswahlknöpfe und setzt das Ergebnis.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.LeakSetupModel;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.LeakSetup;

type
  /// <summary>Je Variante, ob ihr Auswahlknopf angehakt ist.</summary>
  TAtlasLeakChecks = array[TAtlasLeakChoice] of Boolean;

  TAtlasLeakSetupModel = class
  public
    /// <summary>Zeile des Stands: Haken bzw. Kreuz und der Text zur Zeilenart mit dem Wert.</summary>
    class function StatusText(const AStatus: TAtlasLeakStatus): string; static;
    /// <summary>Beschriftung der Variante AChoice; nicht mögliche Varianten sagen das.</summary>
    class function ChoiceCaption(const AInfo: TAtlasLeakSetupInfo; AChoice: TAtlasLeakChoice): string; static;
    /// <summary>Hinweis zum Herunterladen, solange FastMM4 oder FastMM5 nicht gefunden ist.</summary>
    class function NeedsDownloadHint(const AInfo: TAtlasLeakSetupInfo): Boolean; static;
    /// <summary>Haken beim Öffnen: die Vorauswahl, wenn sie möglich ist, sonst keiner.</summary>
    class function Initial(const AInfo: TAtlasLeakSetupInfo): TAtlasLeakChecks; static;
    /// <summary>Ob eine Variante angehakt ist (sonst bleibt „Einrichten …“ gesperrt).</summary>
    class function AnyChosen(const AChecks: TAtlasLeakChecks): Boolean; static;
    /// <summary>Die angehakte Variante; ohne Haken Simple.</summary>
    class function Chosen(const AChecks: TAtlasLeakChecks): TAtlasLeakChoice; static;
    /// <summary>„Bericht als Datei“ nur mit FastMM: Der Speichermanager der RTL meldet nur im Fenster.</summary>
    class function FileReportEnabled(const AChecks: TAtlasLeakChecks): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Hosting.Texts;

const
  cOkMark = #$2713;
  cMissingMark = #$2717;

type
  TLeakTexts = array[Boolean] of TAtlasTestsHostingTextId;

const
  // Je Zeilenart: [nicht erfüllt, erfüllt].
  cStatusTexts: array[TAtlasLeakLine] of TLeakTexts = (
    (TAtlasTestsHostingTextId.LeakPackage, TAtlasTestsHostingTextId.LeakPackage),
    (TAtlasTestsHostingTextId.LeakSource4Missing, TAtlasTestsHostingTextId.LeakSource4Found),
    (TAtlasTestsHostingTextId.LeakSource5Missing, TAtlasTestsHostingTextId.LeakSource5Found),
    (TAtlasTestsHostingTextId.LeakUsesMissing, TAtlasTestsHostingTextId.LeakUsesFound),
    (TAtlasTestsHostingTextId.LeakUsesNotFirst, TAtlasTestsHostingTextId.LeakUsesNotFirst),
    (TAtlasTestsHostingTextId.LeakUsesNotDebug, TAtlasTestsHostingTextId.LeakUsesNotDebug),
    (TAtlasTestsHostingTextId.LeakReportMissing, TAtlasTestsHostingTextId.LeakReportFound),
    (TAtlasTestsHostingTextId.LeakReportNotDebug, TAtlasTestsHostingTextId.LeakReportNotDebug),
    (TAtlasTestsHostingTextId.LeakDefineMissing, TAtlasTestsHostingTextId.LeakDefineFound),
    (TAtlasTestsHostingTextId.LeakFileReportOff, TAtlasTestsHostingTextId.LeakFileReportOn),
    (TAtlasTestsHostingTextId.LeakDllMissing, TAtlasTestsHostingTextId.LeakDllFound),
    (TAtlasTestsHostingTextId.LeakMonitorMissing, TAtlasTestsHostingTextId.LeakMonitorFound),
    (TAtlasTestsHostingTextId.LeakMonitorMissing, TAtlasTestsHostingTextId.LeakMonitorFound));
  cChoiceTexts: array[TAtlasLeakChoice] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.LeakChoiceSimple,
    TAtlasTestsHostingTextId.LeakChoiceFastMM4, TAtlasTestsHostingTextId.LeakChoiceFastMM5);
  cMarks: array[Boolean] of string = (cMissingMark, cOkMark);

{ TAtlasLeakSetupModel }

class function TAtlasLeakSetupModel.StatusText(const AStatus: TAtlasLeakStatus): string;
begin
  Result := cMarks[AStatus.Ok] + ' ' + TAtlasTestsHostingTexts.Fmt(cStatusTexts[AStatus.Line][AStatus.Ok],
    [AStatus.Value]);
end;

class function TAtlasLeakSetupModel.ChoiceCaption(const AInfo: TAtlasLeakSetupInfo; AChoice: TAtlasLeakChoice): string;
begin
  Result := TAtlasTestsHostingTexts.Text(cChoiceTexts[AChoice]);
  if not AInfo.Available(AChoice) then
  begin
    Result := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakChoiceUnavailable, [Result]);
  end;
end;

class function TAtlasLeakSetupModel.NeedsDownloadHint(const AInfo: TAtlasLeakSetupInfo): Boolean;
begin
  Result := (AInfo.Sources[TAtlasLeakChoice.FastMM4].FileName = '') or
    (AInfo.Sources[TAtlasLeakChoice.FastMM5].FileName = '');
end;

class function TAtlasLeakSetupModel.Initial(const AInfo: TAtlasLeakSetupInfo): TAtlasLeakChecks;
begin
  Result := Default(TAtlasLeakChecks);
  if AInfo.Available(AInfo.Preselect) then
  begin
    Result[AInfo.Preselect] := True;
  end;
end;

class function TAtlasLeakSetupModel.AnyChosen(const AChecks: TAtlasLeakChecks): Boolean;
var
  mChoice: TAtlasLeakChoice;
begin
  Result := False;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    Result := Result or AChecks[mChoice];
  end;
end;

class function TAtlasLeakSetupModel.Chosen(const AChecks: TAtlasLeakChecks): TAtlasLeakChoice;
var
  mChoice: TAtlasLeakChoice;
begin
  Result := TAtlasLeakChoice.Simple;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    if AChecks[mChoice] then
    begin
      Result := mChoice;
    end;
  end;
end;

class function TAtlasLeakSetupModel.FileReportEnabled(const AChecks: TAtlasLeakChecks): Boolean;
begin
  // Ohne Haken ist Chosen Simple: auch dann kein Bericht als Datei.
  Result := Chosen(AChecks) <> TAtlasLeakChoice.Simple;
end;

end.
