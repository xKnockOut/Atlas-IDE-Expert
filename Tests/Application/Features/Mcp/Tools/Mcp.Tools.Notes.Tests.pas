unit Mcp.Tools.Notes.Tests;

// get_notes (#3335) über den eingerichteten MCP-Server an einem kleinen Projekt (Atlas.Tests.McpProject):
// Lesezeichen neben der Projektdatei, neu verankert und dem Symbol zugeordnet, Filter, JSON, abgeschaltete Notizen,
// Fehler der Argumente und mcp.disabledTools. Die Ablage bleibt unverändert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpNotesToolTests = class
  public
    /// <summary>Lesezeichen mit neuer Zeile und Symbol; Filter unit und symbol; JSON; die Datei bleibt, wie sie
    /// war; Notizen ohne mcp.notes nur als Satz.</summary>
    [Test]
    procedure ListsBookmarksWithSymbol;
    /// <summary>Falsche Werte für kinds und format sind Fehler.</summary>
    [Test]
    procedure RejectsWrongArguments;
    /// <summary>Mit mcp.disabledTools wird get_notes nicht angeboten.</summary>
    [Test]
    procedure DisabledToolIsNotOffered;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.McpProject;

const
  cBookmarks = '{"format":2,"project":"Lauf.dproj","bookmarks":[{"id":"b1","name":"Anzahl prüfen",' +
    '"file":"Farben.pas","line":3,"lineText":"Result := 2;"}]}';

procedure TMcpNotesToolTests.ListsBookmarksWithSymbol;
var
  mProject: TTestMcpProject;
  mText: string;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.WriteFile('.atlas-bookmarks.json', cBookmarks);
    mProject.Start;
    mText := mProject.Text('get_notes', '{}');
    Assert.Contains(mText, '- Farben.pas:12 „Anzahl prüfen“ (TFarbTafel.Anzahl)');
    Assert.Contains(mText, 'mcp.notes');
    Assert.Contains(mProject.Text('get_notes', '{"symbol":"TFarbTafel"}'), 'Anzahl prüfen');
    Assert.IsFalse(mProject.Text('get_notes', '{"unit":"Wahl"}').Contains('Anzahl prüfen'));
    Assert.Contains(mProject.Text('get_notes', '{"file":"Farben.pas","kinds":["bookmarks"]}'), 'Anzahl prüfen');
    Assert.Contains(mProject.Text('get_notes', '{"format":"json"}'), '"line":12');
    Assert.AreEqual(cBookmarks, TFile.ReadAllText(mProject.PathOf('.atlas-bookmarks.json'), TEncoding.UTF8),
      'der Server schreibt die Ablage nie');
  finally
    mProject.Free;
  end;
end;

procedure TMcpNotesToolTests.RejectsWrongArguments;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    Assert.Contains(mProject.Error('get_notes', '{"kinds":["todos"]}'), 'bookmarks');
    Assert.Contains(mProject.Error('get_notes', '{"format":"xml"}'), 'json');
    Assert.Contains(mProject.Text('get_notes', '{}'), 'keine Lesezeichen-Datei');
  finally
    mProject.Free;
  end;
end;

procedure TMcpNotesToolTests.DisabledToolIsNotOffered;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start(False, '{"mcp":{"disabledTools":["get_notes"]}}');
    Assert.Contains(mProject.Error('get_notes', '{}'), 'mcp.disabledTools');
  finally
    mProject.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpNotesToolTests);

end.
