/// <summary>Beschriftungen zur Prüfung der Änderungen (#2585): Gruppen und Einträge der Ergebnisliste, Hinweis und
/// Fehlermeldungen.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>TAtlasChangesCheckCaptions auf Deutsch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckCaptionsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Je Datei eine Gruppe mit Zeichen, Pfad ab der Wurzel und Anzahl; Dateien mit Befunden zuerst.
    /// </summary>
    [Test]
    procedure ResultsGroupFiles;
    /// <summary>Ein Eintrag nennt Zeile ab 1, Schwere, Meldung und Regel und springt an die Stelle.</summary>
    [Test]
    procedure ResultsItemJumpsToPlace;
    /// <summary>Gewählt wird der erste Befund; jeder Eintrag hat eine eigene Kennung.</summary>
    [Test]
    procedure ResultsSelectFirstFinding;
    /// <summary>Die Überschrift zählt Dateien und Befunde und nennt den Umfang.</summary>
    [Test]
    procedure ResultsTitleCounts;
    /// <summary>Geänderte Projektdatei: ein Hinweis ganz oben.</summary>
    [Test]
    procedure ResultsMentionWidenedCheck;
    /// <summary>Der Hinweis zählt nur Dateien mit Befunden.</summary>
    [Test]
    procedure NoticeCountsFilesWithFindings;
    /// <summary>Keine Arbeitskopie hat einen eigenen Satz, sonst zählt der Grund des Servers.</summary>
    [Test]
    procedure FailureNamesReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions;

const
  /// <summary>Wurzel der Arbeitskopie.</summary>
  cRoot = PathDelim + 'Kasse';

/// <summary>Datei AName der Arbeitskopie.</summary>
function NewEntry(const AName: string; AKind: TAtlasChangesCheckKind; AChecked: Boolean;
  const AFindings: TArray<TAtlasChangesCheckFinding>): TAtlasChangesCheckFile;
begin
  Result := Default(TAtlasChangesCheckFile);
  Result.FileName := cRoot + PathDelim + AName;
  Result.Kind := AKind;
  Result.Checked := AChecked;
  Result.Findings := AFindings;
end;

/// <summary>Befund in Zeile ALine (ab 0).</summary>
function NewFinding(ALine: Integer; ASeverity: TAtlasChangesCheckSeverity;
  const AMessage: string): TAtlasChangesCheckFinding;
begin
  Result.Rule := 'regel-x';
  Result.Severity := ASeverity;
  Result.Line := ALine;
  Result.Message := AMessage;
end;

/// <summary>Vier geänderte Dateien, die dritte mit zwei Befunden.</summary>
function Sample: TAtlasChangesCheckResult;
begin
  Result := Default(TAtlasChangesCheckResult);
  Result.Root := cRoot;
  Result.Files := [
    NewEntry('Beleg.pas', TAtlasChangesCheckKind.Modified, True, nil),
    NewEntry('LIESMICH.md', TAtlasChangesCheckKind.Modified, False, nil),
    NewEntry('Buchung.pas', TAtlasChangesCheckKind.Added, True,
      [NewFinding(8, TAtlasChangesCheckSeverity.Error, 'Rekursion'),
       NewFinding(8, TAtlasChangesCheckSeverity.Hint, 'Unbenutzt')]),
    NewEntry('Alt.pas', TAtlasChangesCheckKind.Deleted, False, nil)];
  Result.Total := Length(Result.Files);
end;

{ TAtlasChangesCheckCaptionsTests }

procedure TAtlasChangesCheckCaptionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasChangesCheckCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasChangesCheckCaptionsTests.ResultsGroupFiles;
var
  mList: TAtlasResultsItemList;
begin
  mList := TAtlasChangesCheckCaptions.Results(Sample);
  Assert.AreEqual(TAtlasChangesCheckCaptions.cResultsOwner, mList.Owner);
  Assert.AreEqual(4, Integer(Length(mList.Groups)), 'je Datei eine Gruppe');
  Assert.AreEqual('✖ Buchung.pas (2)', mList.Groups[0].Caption);
  Assert.AreEqual(cRoot + PathDelim + 'Buchung.pas', mList.Groups[0].FileName);
  Assert.AreEqual(2, Integer(Length(mList.Groups[0].Items)), 'Einträge');
  Assert.AreEqual('✓ Beleg.pas (0)', mList.Groups[1].Caption);
  Assert.AreEqual('– LIESMICH.md', mList.Groups[2].Caption);
  Assert.AreEqual('– Alt.pas (gelöscht)', mList.Groups[3].Caption);
end;

procedure TAtlasChangesCheckCaptionsTests.ResultsItemJumpsToPlace;
var
  mItem: TAtlasResultsItem;
begin
  mItem := TAtlasChangesCheckCaptions.Results(Sample).Groups[0].Items[0];
  Assert.AreEqual('9: Fehler · Rekursion (regel-x)', mItem.Caption);
  Assert.AreEqual(cRoot + PathDelim + 'Buchung.pas', mItem.FileName);
  Assert.AreEqual(8, mItem.Line, 'Zeile ab 0');
end;

procedure TAtlasChangesCheckCaptionsTests.ResultsSelectFirstFinding;
var
  mList: TAtlasResultsItemList;
  mClean: TAtlasChangesCheckResult;
begin
  mList := TAtlasChangesCheckCaptions.Results(Sample);
  Assert.AreNotEqual('', mList.SelectId);
  Assert.AreEqual(mList.Groups[0].Items[0].Id, mList.SelectId);
  Assert.AreNotEqual(mList.Groups[0].Items[0].Id, mList.Groups[0].Items[1].Id, 'eigene Kennung in derselben Zeile');
  mClean := Sample;
  mClean.Files := Copy(mClean.Files, 0, 2);
  Assert.AreEqual('', TAtlasChangesCheckCaptions.Results(mClean).SelectId, 'ohne Befund');
end;

procedure TAtlasChangesCheckCaptionsTests.ResultsTitleCounts;
var
  mResult: TAtlasChangesCheckResult;
begin
  mResult := Sample;
  Assert.AreEqual('Änderungen geprüft: 4 Dateien, 2 Befunde', TAtlasChangesCheckCaptions.Results(mResult).Title);
  mResult.Files := Copy(mResult.Files, 0, 1);
  Assert.AreEqual('Änderungen geprüft: 1 Datei, keine Befunde', TAtlasChangesCheckCaptions.Results(mResult).Title);
  mResult.Files[0].Findings := [NewFinding(0, TAtlasChangesCheckSeverity.Info, 'M')];
  mResult.ChangedLines := True;
  Assert.AreEqual('Änderungen geprüft: 1 Datei, 1 Befund (nur geänderte Zeilen)',
    TAtlasChangesCheckCaptions.Results(mResult).Title);
end;

procedure TAtlasChangesCheckCaptionsTests.ResultsMentionWidenedCheck;
var
  mResult: TAtlasChangesCheckResult;
  mList: TAtlasResultsItemList;
begin
  mResult := Sample;
  mResult.Widened := ['Kasse.dproj', 'atlas.json'];
  mList := TAtlasChangesCheckCaptions.Results(mResult);
  Assert.AreEqual(5, Integer(Length(mList.Groups)), 'eine Zeile mehr');
  Assert.AreEqual('Projektdatei geändert: Die Kommandozeile prüft zusätzlich alle Units (Kasse.dproj, atlas.json)',
    mList.Groups[0].Caption);
  Assert.AreEqual('', mList.Groups[0].FileName, 'kein Sprung');
  Assert.AreEqual('✖ Buchung.pas (2)', mList.Groups[1].Caption);
end;

procedure TAtlasChangesCheckCaptionsTests.NoticeCountsFilesWithFindings;
var
  mResult: TAtlasChangesCheckResult;
begin
  mResult := Sample;
  Assert.AreEqual('Atlas meldet 2 Befunde in 1 Datei.', TAtlasChangesCheckCaptions.Notice(mResult));
  mResult.Files[0].Findings := [NewFinding(0, TAtlasChangesCheckSeverity.Info, 'M')];
  Assert.AreEqual('Atlas meldet 3 Befunde in 2 Dateien.', TAtlasChangesCheckCaptions.Notice(mResult));
end;

procedure TAtlasChangesCheckCaptionsTests.FailureNamesReason;
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mAnswer := Default(TAtlasChangesCheckAnswer);
  mAnswer.Error := TAtlasChangesCheckError.NoWorkingCopy;
  mAnswer.Reason := 'not a git repository';
  Assert.AreEqual('Atlas: Änderungen nicht geprüft, weil das Projekt in keiner Arbeitskopie von Git oder SVN liegt.',
    TAtlasChangesCheckCaptions.Failure(mAnswer));
  mAnswer.Error := TAtlasChangesCheckError.ToolMissing;
  mAnswer.Reason := 'git nicht gefunden';
  Assert.AreEqual('Atlas: Änderungen nicht geprüft: git nicht gefunden', TAtlasChangesCheckCaptions.Failure(mAnswer));
  mAnswer.Error := TAtlasChangesCheckError.Failed;
  mAnswer.Reason := '';
  Assert.AreEqual('Atlas: Änderungen nicht geprüft, weil der Atlas-Server keine brauchbare Antwort geliefert hat.',
    TAtlasChangesCheckCaptions.Failure(mAnswer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckCaptionsTests);

end.
