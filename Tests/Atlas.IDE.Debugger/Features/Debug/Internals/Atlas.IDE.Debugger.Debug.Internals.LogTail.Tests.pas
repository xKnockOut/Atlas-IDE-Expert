unit Atlas.IDE.Debugger.Debug.Internals.LogTail.Tests;

// Logdatei mitlesen (#4002): ab dem Ende beim Start, angefangene Zeilen, Rotation und Neuanlage, Kodierung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLogTailTests = class
  private
    /// <summary>Inhalt der Logdatei.</summary>
    FBytes: TBytes;
    /// <summary>Die Datei fehlt.</summary>
    FMissing: Boolean;
    /// <summary>Die Datei gibt es, sie lässt sich aber nicht öffnen.</summary>
    FLocked: Boolean;
    /// <summary>Die Datei nennt ihre Länge, liefert aber keine Bytes (Netzlaufwerk hakt).</summary>
    FUnreadable: Boolean;
    /// <summary>Kennung und Schreibzeit der Datei; anfangs unbekannt.</summary>
    FStamp: TAtlasLogStamp;
    /// <summary>Die Datei ist offen, ihre Länge lässt sich aber nicht abfragen (Verbindung abgebrochen).</summary>
    FNoSize: Boolean;
    /// <summary>Größe und Schreibzeit lassen sich ohne Öffnen nennen.</summary>
    FVisible: Boolean;
    /// <summary>Hängt das Programm an, während Atlas die Datei öffnet; '' = nichts.</summary>
    FGrowOnOpen: string;
    /// <summary>Wie oft die Datei geöffnet wurde.</summary>
    FOpened: Integer;
    /// <summary>Mitlesen der Datei aus FBytes, noch nicht gestartet.</summary>
    function NewTail: IAtlasLogTail;
    /// <summary>Größe und Schreibzeit, wie Windows sie ohne Öffnen nennt; False ohne FVisible.</summary>
    function Look(out ASight: TAtlasLogSight): Boolean;
    /// <summary>Hängt AText in UTF-8 an.</summary>
    procedure Append(const AText: string);
    /// <summary>Ersetzt den Inhalt durch AText in UTF-8.</summary>
    procedure Replace(const AText: string);
    /// <summary>Die Datei hat die Kennung AFileId und wurde zuletzt zur Zeit AWritten geschrieben.</summary>
    procedure Stamp(AFileId, AWritten: UInt64);
    /// <summary>Neue Zeilen, durch „|“ getrennt.</summary>
    function Lines(const ATail: IAtlasLogTail): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsFromTheEndAtStart;
    [Test]
    procedure BegunLineWaitsForItsEnd;
    [Test]
    procedure FlushGivesTheRest;
    [Test]
    procedure FileCreatedLaterIsReadFromItsBeginning;
    [Test]
    procedure ShorterFileIsReadFromItsBeginning;
    [Test]
    procedure NewFileOfSameOrGreaterLengthIsNoticed;
    /// <summary>Beim Programmstart mit demselben Inhalt neu geschrieben: Länge und Bytes sagen nichts, die Schreibzeit
    /// schon.</summary>
    [Test]
    procedure SameContentWrittenAgainIsRead;
    /// <summary>Neu angelegt mit demselben Anfang und schon länger: An der Kennung zu erkennen.</summary>
    [Test]
    procedure SameContentInANewFileIsReadWhenLonger;
    /// <summary>Angehängte Zeilen ändern die Schreibzeit auch; der Altbestand kommt nicht mit.</summary>
    [Test]
    procedure AppendedLinesAreNoNewFile;
    /// <summary>Schließt das Programm die Datei nach dem Schreiben, ändert Windows die Schreibzeit noch einmal.
    /// </summary>
    [Test]
    procedure LaterWriteTimeAfterReadingIsNoNewFile;
    /// <summary>Ohne Angaben (Netzlaufwerk) gelten nur Länge und Inhalt; eine andere Kennung allein zählt nicht.
    /// </summary>
    [Test]
    procedure UnknownStampIsNoNewFile;
    [Test]
    procedure BegunLineOfTheOldFileIsKept;
    [Test]
    procedure LockedFileContinuesWhereItWas;
    /// <summary>Beim Start gesperrt: Der Altbestand kommt nicht ins Protokoll, neue Zeilen schon.</summary>
    [Test]
    procedure FileLockedAtStartIsReadFromItsEnd;
    /// <summary>Beim Start gesperrt und dann gelöscht: Was danach entsteht, ist neu.</summary>
    [Test]
    procedure FileLockedAtStartAndThenReplacedIsNew;
    /// <summary>Eine gescheiterte Abfrage der Länge ist keine Rotation.</summary>
    [Test]
    procedure FailedSizeIsNoRotation;
    /// <summary>Scheitert die Abfrage der Länge schon beim Start, beginnt das Lesen am späteren Ende.</summary>
    [Test]
    procedure FailedSizeAtStartReadsFromTheEnd;
    [Test]
    procedure UnreadableFileIsNotTakenForANewOne;
    [Test]
    procedure DetectsUtf8AndCodePagePerLine;
    [Test]
    procedure LargeGrowthComesInParts;
    /// <summary>Gleiche Größe und Schreibzeit: Die Datei bleibt zu, damit ihr Programm sie öffnen kann (#4308).
    /// </summary>
    [Test]
    procedure UnchangedFileIsNotOpened;
    /// <summary>Das letzte Lesen nach dem Ende des Programms öffnet auch eine unverändert wirkende Datei.</summary>
    [Test]
    procedure ReadAnywayOpensUnchangedFile;
    /// <summary>Ließ sich die geänderte Datei gerade nicht öffnen, versucht es der nächste Takt wieder.</summary>
    [Test]
    procedure LockedChangeIsTriedAgain;
    /// <summary>Beim Start gesperrt, die Größe ist aber bekannt: Was danach kommt, fehlt nicht.</summary>
    [Test]
    procedure KnownSizeAtStartKeepsTheFirstLines;
    /// <summary>Wächst die Datei, während sie beim Start geöffnet wird, zählen die neuen Zeilen zur Sitzung.</summary>
    [Test]
    procedure LinesWrittenWhileOpeningBelongToTheSession;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Debugger.Debug.Internals.LogTail;

const
  cFileName = 'C:\Log\kasse.log';
  cWesternCodePage = 1252;

type
  /// <summary>Leere Datei, die eine andere Länge nennt.</summary>
  TClaimingStream = class(TBytesStream)
  private
    FClaimed: Int64;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(AClaimed: Int64);
  end;

constructor TClaimingStream.Create(AClaimed: Int64);
begin
  inherited Create(nil);
  FClaimed := AClaimed;
end;

function TClaimingStream.GetSize: Int64;
begin
  Result := FClaimed;
end;

{ TAtlasLogTailTests }

procedure TAtlasLogTailTests.Setup;
begin
  FBytes := nil;
  FMissing := False;
  FLocked := False;
  FUnreadable := False;
  FNoSize := False;
  FStamp := Default(TAtlasLogStamp);
  FVisible := False;
  FOpened := 0;
  FGrowOnOpen := '';
end;

procedure TAtlasLogTailTests.TearDown;
begin
  FBytes := nil;
  FGrowOnOpen := '';
end;

function TAtlasLogTailTests.Look(out ASight: TAtlasLogSight): Boolean;
begin
  ASight.Size := Length(FBytes);
  ASight.Written := FStamp.Written;
  Result := FVisible and not FMissing;
end;

function TAtlasLogTailTests.NewTail: IAtlasLogTail;
begin
  Result := TAtlasLogTail.Create(cFileName,
    function(const AFileName: string; out AMissing: Boolean; out AStamp: TAtlasLogStamp): TStream
    begin
      Assert.AreEqual(cFileName, AFileName);
      Inc(FOpened);
      Append(FGrowOnOpen);
      Result := nil;
      AMissing := FMissing;
      AStamp := FStamp;
      if FNoSize then
      begin
        Result := TClaimingStream.Create(-1);
      end
      else if FUnreadable then
      begin
        Result := TClaimingStream.Create(Length(FBytes));
      end
      else if not FMissing and not FLocked then
      begin
        Result := TBytesStream.Create(FBytes);
      end;
    end,
    function(const AFileName: string; out ASight: TAtlasLogSight): Boolean
    begin
      Result := Look(ASight);
    end, cWesternCodePage);
end;

procedure TAtlasLogTailTests.Append(const AText: string);
begin
  FBytes := FBytes + TEncoding.UTF8.GetBytes(AText);
end;

procedure TAtlasLogTailTests.Replace(const AText: string);
begin
  FBytes := TEncoding.UTF8.GetBytes(AText);
end;

procedure TAtlasLogTailTests.Stamp(AFileId, AWritten: UInt64);
begin
  FStamp.FileId := AFileId;
  FStamp.Written := AWritten;
end;

function TAtlasLogTailTests.Lines(const ATail: IAtlasLogTail): string;
var
  mLines: TArray<string>;
begin
  Assert.IsFalse(ATail.Poll(mLines), 'alles gelesen');
  Result := string.Join('|', mLines);
end;

procedure TAtlasLogTailTests.ReadsFromTheEndAtStart;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#13#10);
  mTail := NewTail;
  mTail.Start;
  Assert.AreEqual(cFileName, mTail.FileName);
  Assert.AreEqual('', Lines(mTail), 'der Stand beim Start zählt nicht');
  Append('eins'#13#10'zwei'#10);
  Assert.AreEqual('eins|zwei', Lines(mTail));
  Assert.AreEqual('', Lines(mTail), 'jede Zeile einmal');
end;

procedure TAtlasLogTailTests.BegunLineWaitsForItsEnd;
var
  mTail: IAtlasLogTail;
begin
  mTail := NewTail;
  mTail.Start;
  Append('Verbin');
  Assert.AreEqual('', Lines(mTail));
  Append('dung steht'#13#10);
  Assert.AreEqual('Verbindung steht', Lines(mTail));
end;

procedure TAtlasLogTailTests.FlushGivesTheRest;
var
  mTail: IAtlasLogTail;
begin
  mTail := NewTail;
  mTail.Start;
  Append('eins'#10'Ende ohne Umbruch');
  Assert.AreEqual('eins', Lines(mTail));
  Assert.AreEqual('Ende ohne Umbruch', string.Join('|', mTail.Flush));
  Assert.AreEqual(0, Integer(Length(mTail.Flush)));
end;

procedure TAtlasLogTailTests.FileCreatedLaterIsReadFromItsBeginning;
var
  mTail: IAtlasLogTail;
begin
  FMissing := True;
  mTail := NewTail;
  mTail.Start;
  Assert.AreEqual('', Lines(mTail));
  FMissing := False;
  FBytes := TEncoding.UTF8.GetPreamble;
  Append('erste Zeile'#13#10);
  Assert.AreEqual('erste Zeile', Lines(mTail), 'ohne die Kennung der Kodierung');
end;

procedure TAtlasLogTailTests.ShorterFileIsReadFromItsBeginning;
var
  mTail: IAtlasLogTail;
begin
  Append('eine lange alte Zeile'#10);
  mTail := NewTail;
  mTail.Start;
  Replace('neu'#10);
  Assert.AreEqual('neu', Lines(mTail));
end;

procedure TAtlasLogTailTests.NewFileOfSameOrGreaterLengthIsNoticed;
var
  mTail: IAtlasLogTail;
begin
  Append('alt1'#10);
  mTail := NewTail;
  mTail.Start;
  Replace('neu1'#10);
  Assert.AreEqual('neu1', Lines(mTail), 'gleich lang');
  Replace('noch einmal neu'#10'und länger'#10);
  Assert.AreEqual('noch einmal neu|und länger', Lines(mTail), 'länger');
end;

procedure TAtlasLogTailTests.SameContentWrittenAgainIsRead;
var
  mTail: IAtlasLogTail;
begin
  Append('Start'#10'bereit'#10);
  Stamp(7, 100);
  mTail := NewTail;
  mTail.Start;
  Assert.AreEqual('', Lines(mTail));
  Stamp(7, 200);
  Assert.AreEqual('Start|bereit', Lines(mTail));
  Append('weiter'#10);
  Stamp(7, 300);
  Assert.AreEqual('weiter', Lines(mTail), 'danach wie sonst');
end;

procedure TAtlasLogTailTests.SameContentInANewFileIsReadWhenLonger;
var
  mTail: IAtlasLogTail;
begin
  Append('Start'#10'bereit'#10);
  Stamp(7, 100);
  mTail := NewTail;
  mTail.Start;
  Append('weiter'#10);
  Stamp(8, 200);
  Assert.AreEqual('Start|bereit|weiter', Lines(mTail));
end;

procedure TAtlasLogTailTests.AppendedLinesAreNoNewFile;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  Stamp(7, 100);
  mTail := NewTail;
  mTail.Start;
  Append('heute'#10);
  Stamp(7, 200);
  Assert.AreEqual('heute', Lines(mTail));
end;

procedure TAtlasLogTailTests.LaterWriteTimeAfterReadingIsNoNewFile;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  Stamp(7, 100);
  mTail := NewTail;
  mTail.Start;
  Append('heute'#10);
  Assert.AreEqual('heute', Lines(mTail));
  Stamp(7, 200);
  Assert.AreEqual('', Lines(mTail), 'geschlossen, nichts Neues');
  Stamp(8, 300);
  Assert.AreEqual('', Lines(mTail), 'auch nicht bei einer Kennung, die von selbst wechselt');
end;

procedure TAtlasLogTailTests.UnknownStampIsNoNewFile;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  Stamp(7, 100);
  mTail := NewTail;
  mTail.Start;
  Stamp(0, 0);
  Assert.AreEqual('', Lines(mTail), 'diesmal ohne Angaben');
  Stamp(8, 100);
  Assert.AreEqual('', Lines(mTail), 'andere Kennung ohne neue Schreibzeit');
  Append('heute'#10);
  Stamp(0, 200);
  Assert.AreEqual('heute', Lines(mTail), 'neue Schreibzeit ohne Kennung');
end;

procedure TAtlasLogTailTests.BegunLineOfTheOldFileIsKept;
var
  mTail: IAtlasLogTail;
begin
  Append('alte Datei mit Text'#10);
  mTail := NewTail;
  mTail.Start;
  Append('letzte Worte');
  Assert.AreEqual('', Lines(mTail));
  Replace('neu'#10);
  Assert.AreEqual('letzte Worte|neu', Lines(mTail));
end;

procedure TAtlasLogTailTests.UnreadableFileIsNotTakenForANewOne;
var
  mTail: IAtlasLogTail;
  mLines: TArray<string>;
begin
  Append('gestern'#10);
  mTail := NewTail;
  mTail.Start;
  FUnreadable := True;
  Assert.IsFalse(mTail.Poll(mLines));
  Assert.AreEqual(0, Integer(Length(mLines)));
  FUnreadable := False;
  Append('heute'#10);
  Assert.AreEqual('heute', Lines(mTail), 'nicht noch einmal von vorn');
end;

procedure TAtlasLogTailTests.LockedFileContinuesWhereItWas;
var
  mTail: IAtlasLogTail;
begin
  mTail := NewTail;
  mTail.Start;
  Append('eins'#10);
  Assert.AreEqual('eins', Lines(mTail));
  FLocked := True;
  Assert.AreEqual('', Lines(mTail));
  FLocked := False;
  Append('zwei'#10);
  Assert.AreEqual('zwei', Lines(mTail));
end;

procedure TAtlasLogTailTests.FileLockedAtStartIsReadFromItsEnd;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10'vorgestern'#10);
  FLocked := True;
  mTail := NewTail;
  mTail.Start;
  Assert.AreEqual('', Lines(mTail), 'noch gesperrt');
  FLocked := False;
  Assert.AreEqual('', Lines(mTail), 'der Altbestand zählt nicht');
  Append('heute'#10);
  Assert.AreEqual('heute', Lines(mTail));
end;

procedure TAtlasLogTailTests.FileLockedAtStartAndThenReplacedIsNew;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  FLocked := True;
  mTail := NewTail;
  mTail.Start;
  FMissing := True;
  Assert.AreEqual('', Lines(mTail), 'gelöscht');
  FMissing := False;
  FLocked := False;
  Replace('neu'#10);
  Assert.AreEqual('neu', Lines(mTail));
end;

procedure TAtlasLogTailTests.FailedSizeIsNoRotation;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  mTail := NewTail;
  mTail.Start;
  FNoSize := True;
  Assert.AreEqual('', Lines(mTail));
  FNoSize := False;
  Assert.AreEqual('', Lines(mTail), 'nicht noch einmal von vorn');
  Append('heute'#10);
  Assert.AreEqual('heute', Lines(mTail));
end;

procedure TAtlasLogTailTests.FailedSizeAtStartReadsFromTheEnd;
var
  mTail: IAtlasLogTail;
begin
  Append('gestern'#10);
  FNoSize := True;
  mTail := NewTail;
  mTail.Start;
  FNoSize := False;
  Assert.AreEqual('', Lines(mTail), 'der Altbestand zählt nicht');
  Append('heute'#10);
  Assert.AreEqual('heute', Lines(mTail));
end;

procedure TAtlasLogTailTests.DetectsUtf8AndCodePagePerLine;
var
  mTail: IAtlasLogTail;
begin
  mTail := NewTail;
  mTail.Start;
  Append('Prüfung in UTF-8'#10);
  // „Prüfung“ in Windows-1252: ü ist ein einzelnes Byte und so kein gültiges UTF-8.
  FBytes := FBytes + TBytes.Create($50, $72, $FC, $66, $75, $6E, $67, 10);
  Assert.AreEqual('Prüfung in UTF-8|Prüfung', Lines(mTail));
end;

procedure TAtlasLogTailTests.LargeGrowthComesInParts;
const
  cLineBytes = 1024;
var
  mTail: IAtlasLogTail;
  mLines: TArray<string>;
  mTotal, mWritten: Integer;
begin
  mTail := NewTail;
  mTail.Start;
  mWritten := TAtlasLogTail.cMaxBytes div cLineBytes + 10;
  Append(StringOfChar(Char('x'), cLineBytes - 1) + #10);
  while Length(FBytes) < mWritten * cLineBytes do
  begin
    FBytes := FBytes + FBytes;
  end;
  mWritten := Length(FBytes) div cLineBytes;
  mTotal := 0;
  while mTail.Poll(mLines) do
  begin
    Assert.IsTrue(Length(mLines) > 0, 'jeder Teil bringt Zeilen');
    Inc(mTotal, Length(mLines));
  end;
  Inc(mTotal, Length(mLines));
  Assert.AreEqual(mWritten, mTotal);
end;

procedure TAtlasLogTailTests.UnchangedFileIsNotOpened;
var
  mTail: IAtlasLogTail;
begin
  FVisible := True;
  Append('gestern'#10);
  Stamp(1, 100);
  mTail := NewTail;
  mTail.Start;
  Assert.AreEqual('', Lines(mTail));
  FOpened := 0;
  Assert.AreEqual('', Lines(mTail));
  Assert.AreEqual(0, FOpened, 'unverändert');
  Append('eins'#10);
  Assert.AreEqual('eins', Lines(mTail));
  Assert.AreEqual(1, FOpened, 'gewachsen');
  Assert.AreEqual('', Lines(mTail));
  Assert.AreEqual(1, FOpened, 'wieder unverändert');
  Stamp(1, 200);
  Assert.AreEqual('', Lines(mTail));
  Assert.AreEqual(2, FOpened, 'neue Schreibzeit');
  FMissing := True;
  Assert.AreEqual('', Lines(mTail));
  Assert.AreEqual(3, FOpened, 'ohne Angaben wie bisher öffnen');
end;

procedure TAtlasLogTailTests.ReadAnywayOpensUnchangedFile;
var
  mTail: IAtlasLogTail;
begin
  FVisible := True;
  mTail := NewTail;
  mTail.Start;
  Lines(mTail);
  FOpened := 0;
  mTail.ReadAnyway;
  Lines(mTail);
  Assert.AreEqual(1, FOpened);
end;

procedure TAtlasLogTailTests.LockedChangeIsTriedAgain;
var
  mTail: IAtlasLogTail;
begin
  FVisible := True;
  mTail := NewTail;
  mTail.Start;
  Lines(mTail);
  Append('eins'#10);
  FLocked := True;
  Assert.AreEqual('', Lines(mTail));
  FLocked := False;
  Assert.AreEqual('eins', Lines(mTail), 'seitdem unverändert, aber noch nicht gelesen');
end;

procedure TAtlasLogTailTests.KnownSizeAtStartKeepsTheFirstLines;
var
  mTail: IAtlasLogTail;
begin
  FVisible := True;
  FLocked := True;
  Append('gestern'#10);
  mTail := NewTail;
  mTail.Start;
  Append('eins'#10);
  FLocked := False;
  Assert.AreEqual('eins', Lines(mTail));
end;

procedure TAtlasLogTailTests.LinesWrittenWhileOpeningBelongToTheSession;
var
  mTail: IAtlasLogTail;
begin
  FVisible := True;
  Append('gestern'#10);
  FGrowOnOpen := 'eins'#10;
  mTail := NewTail;
  mTail.Start;
  FGrowOnOpen := '';
  Assert.AreEqual('eins', Lines(mTail));
end;

end.
