unit Core.ChangesCheck.Buffers.Tests;

// Texte des Editors für die Prüfung der Änderungen (#2585): mitgeschickte vor offenen Dokumenten vor der Platte; nur
// abweichende Texte zählen als ungespeichert.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes;

type
  [TestFixture]
  TChangesBuffersTests = class
  private
    FFolder: string;
    /// <summary>Voller Pfad zu AName unter dem Ordner des Tests.</summary>
    function Path(const AName: string): string;
    /// <summary>Text AText zu AName, wie ihn der Editor hat.</summary>
    function TextOf(const AName, AText: string): TChangesCheckText;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsTheDiskWithoutBuffer;
    [Test]
    procedure SentTextWinsOverOpenDocument;
    [Test]
    procedure OpenDocumentWinsOverDisk;
    /// <summary>Andere Zeilenenden und ein Umbruch am Dateiende sind keine Änderung: Der Editor hat sie beim Laden
    /// vereinheitlicht.</summary>
    [Test]
    procedure SameTextIsNotUnsaved;
    /// <summary>Ein Text ohne Datei gehört zu keiner Arbeitskopie.</summary>
    [Test]
    procedure TextWithoutFileIsIgnored;
    /// <summary>Der Leser für Regeln und Include-Dateien liest wie Read.</summary>
    [Test]
    procedure ReaderReadsBuffers;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Tests.TempFolder,
  Core.ChangesCheck.Buffers;

{ TChangesBuffersTests }

function TChangesBuffersTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

function TChangesBuffersTests.TextOf(const AName, AText: string): TChangesCheckText;
begin
  Result := Default(TChangesCheckText);
  Result.FileName := Path(AName);
  Result.Text := AText;
end;

procedure TChangesBuffersTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-changes-buffers-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(Path('A.pas'), 'unit A;'#13#10'end.'#13#10, TEncoding.UTF8);
end;

procedure TChangesBuffersTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TChangesBuffersTests.ReadsTheDiskWithoutBuffer;
var
  mBuffers: TChangesBuffers;
  mText: string;
begin
  mBuffers := TChangesBuffers.Create(nil, nil, nil);
  try
    Assert.IsTrue(mBuffers.Read(Path('A.pas'), mText));
    Assert.AreEqual('unit A;'#13#10'end.'#13#10, mText);
    Assert.IsFalse(mBuffers.IsUnsaved(Path('A.pas')));
    Assert.IsFalse(mBuffers.Read(Path('Fehlt.pas'), mText));
  finally
    mBuffers.Free;
  end;
end;

procedure TChangesBuffersTests.SentTextWinsOverOpenDocument;
var
  mBuffers: TChangesBuffers;
  mText: string;
begin
  mBuffers := TChangesBuffers.Create([TextOf('A.pas', 'geschickt')], [TextOf('A.pas', 'offen')], nil);
  try
    Assert.IsTrue(mBuffers.Read(Path('A.pas'), mText));
    Assert.AreEqual('geschickt', mText);
    Assert.AreEqual(1, Integer(Length(mBuffers.Unsaved)));
    Assert.AreEqual(Path('A.pas'), mBuffers.Unsaved[0]);
  finally
    mBuffers.Free;
  end;
end;

procedure TChangesBuffersTests.OpenDocumentWinsOverDisk;
var
  mBuffers: TChangesBuffers;
  mText: string;
begin
  mBuffers := TChangesBuffers.Create(nil, [TextOf('A.pas', 'offen')], nil);
  try
    Assert.IsTrue(mBuffers.Read(Path('A.pas'), mText));
    Assert.AreEqual('offen', mText);
    Assert.IsTrue(mBuffers.IsUnsaved(Path('A.pas')));
  finally
    mBuffers.Free;
  end;
end;

procedure TChangesBuffersTests.SameTextIsNotUnsaved;
var
  mBuffers: TChangesBuffers;
  mText: string;
begin
  // Der mitgeschickte Text gleicht der Platte: Das ältere offene Dokument gilt trotzdem nicht.
  mBuffers := TChangesBuffers.Create([TextOf('A.pas', 'unit A;'#10'end.')], [TextOf('A.pas', 'veraltet')], nil);
  try
    Assert.IsFalse(mBuffers.IsUnsaved(Path('A.pas')));
    Assert.AreEqual(0, Integer(Length(mBuffers.Unsaved)));
    Assert.IsTrue(mBuffers.Read(Path('A.pas'), mText));
    Assert.AreEqual('unit A;'#13#10'end.'#13#10, mText);
  finally
    mBuffers.Free;
  end;
end;

procedure TChangesBuffersTests.TextWithoutFileIsIgnored;
var
  mBuffers: TChangesBuffers;
  mText: string;
begin
  mBuffers := TChangesBuffers.Create([TextOf('Neu.pas', 'unit Neu;')], nil, nil);
  try
    Assert.IsFalse(mBuffers.IsUnsaved(Path('Neu.pas')));
    Assert.IsFalse(mBuffers.Read(Path('Neu.pas'), mText));
  finally
    mBuffers.Free;
  end;
end;

procedure TChangesBuffersTests.ReaderReadsBuffers;
var
  mBuffers: TChangesBuffers;
  mReader: TProjectReadText;
  mText: string;
begin
  mBuffers := TChangesBuffers.Create([TextOf('A.pas', 'geschickt')], nil, nil);
  try
    mReader := mBuffers.Reader();
    Assert.IsTrue(mReader(Path('A.pas'), mText));
    Assert.AreEqual('geschickt', mText);
    mReader := nil;
  finally
    mBuffers.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangesBuffersTests);

end.
