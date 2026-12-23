/// <summary>Tests der Zuordnung Zeile zu Punkt der Checkliste an einer wirklich gesetzten Beschreibung.</summary>
/// <remarks>Gesetzt wird mit TAtlasDocTypeset und einer festen Zeichenbreite.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.DocTasks.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasDocTaskLines.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasDocTaskLinesTests = class
  private
    /// <summary>Je Zeile der gesetzten Beschreibung AMarkdown die Nummer des Punkts, „-“ ohne.</summary>
    class function TasksOf(const AMarkdown: string; AWidth: Integer): string; static;
  public
    /// <summary>Jede Zeile mit Kästchen gehört zu ihrem Punkt, der Text davor und danach zu keinem.</summary>
    [Test]
    procedure EveryBoxIsItsOwnItem;
    /// <summary>Umbrochene Zeilen gehören zum Punkt darüber.</summary>
    [Test]
    procedure WrappedLinesBelongToTheItem;
    /// <summary>Unterpunkte ohne Kästchen gehören zum übergeordneten Punkt, solche mit Kästchen sind eigene.</summary>
    [Test]
    procedure NestedItems;
    /// <summary>Ein Codeblock unter der Liste ist eingerückt, gehört aber zu keinem Punkt.</summary>
    [Test]
    procedure CodeBelowTheListIsNoItem;
    /// <summary>Außerhalb der Zeilen und ohne Checkliste gibt es keinen Punkt.</summary>
    [Test]
    procedure OutsideThereIsNoItem;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset,
  Atlas.IDE.Tracker.Issues.Contract.Markdown,
  Atlas.IDE.Tracker.Issues.Hosting.DocTasks,
  Atlas.IDE.Tracker.Issues.Markdown;

const
  cWide = 600;
  cNarrow = 120;
  cLineHeight = 16;
  cCharWidth = 7;

/// <summary>Feste Breite je Zeichen.</summary>
function Measure(const AText: string; const AFace: TAtlasDocFace): Integer;
begin
  Result := cCharWidth * Length(AText);
end;

/// <summary>Ist ATarget das Ziel eines Kästchens?</summary>
function IsTask(ATarget: string): Boolean;
var
  mIndex: Integer;
begin
  Result := TAtlasTrackerMarkdown.TaskIndexOf(ATarget, mIndex);
end;

/// <summary>Beschreibung AMarkdown, gesetzt auf AWidth Pixel.</summary>
function LayoutOf(const AMarkdown: string; AWidth: Integer): TAtlasDocLayout;
begin
  Result := TAtlasDocTypeset.Build(TAtlasTrackerMarkdown.Segments(AMarkdown, TAtlasMarkdownTasks.Clickable)[0].Doc,
    AWidth, TAtlasDocMetrics.Create(cLineHeight, cLineHeight, 1), Measure, TAtlasDocLabels.German);
end;

class function TAtlasDocTaskLinesTests.TasksOf(const AMarkdown: string; AWidth: Integer): string;
var
  mLayout: TAtlasDocLayout;
  mLine, mLink, mTask: Integer;
  mParts: TArray<string>;
begin
  mLayout := LayoutOf(AMarkdown, AWidth);
  mParts := nil;
  for mLine := 0 to High(mLayout.Lines) do
  begin
    mLink := TAtlasDocTaskLines.TaskLinkOf(mLayout, mLine, IsTask);
    if (mLink >= 0) and TAtlasTrackerMarkdown.TaskIndexOf(mLayout.Links[mLink].Url, mTask) then
    begin
      mParts := mParts + [IntToStr(mTask)];
    end
    else
    begin
      mParts := mParts + ['-'];
    end;
  end;
  Result := string.Join(' ', mParts);
end;

procedure TAtlasDocTaskLinesTests.EveryBoxIsItsOwnItem;
begin
  Assert.AreEqual('- 0 1 - -', TasksOf('Vorweg'#10#10'- [ ] eins'#10'- [x] zwei'#10'- ohne'#10#10'Danach', cWide));
end;

procedure TAtlasDocTaskLinesTests.WrappedLinesBelongToTheItem;
begin
  Assert.AreEqual('0 0 0 0 1', TasksOf('- [ ] ein langer Punkt über mehrere Zeilen'#10'- [ ] zwei', cNarrow));
end;

procedure TAtlasDocTaskLinesTests.NestedItems;
begin
  Assert.AreEqual('0 0 1 2', TasksOf('- [ ] eins'#10'  - Notiz'#10'  - [ ] innen'#10'- [ ] zwei', cWide));
end;

procedure TAtlasDocTaskLinesTests.CodeBelowTheListIsNoItem;
begin
  Assert.AreEqual('0 -', TasksOf('- [ ] eins'#10#10'```'#10'code'#10'```', cWide));
  Assert.AreEqual('0 - -', TasksOf('- [ ] eins'#10#10'```'#10'code'#10'```'#10#10'Danach', cWide));
  Assert.AreEqual('0 -', TasksOf('- [ ] eins'#10#10'> Zitat', cWide), 'Zitat');
  Assert.AreEqual('0 - -', TasksOf('- [ ] eins'#10#10'| A | B |'#10'|---|---|'#10'| c | d |', cWide), 'Tabelle');
end;

procedure TAtlasDocTaskLinesTests.OutsideThereIsNoItem;
var
  mLayout: TAtlasDocLayout;
begin
  mLayout := LayoutOf('- [ ] eins', cWide);
  Assert.AreEqual(-1, TAtlasDocTaskLines.TaskLinkOf(mLayout, -1, IsTask));
  Assert.AreEqual(-1, TAtlasDocTaskLines.TaskLinkOf(mLayout, 7, IsTask));
  Assert.AreEqual('- -', TasksOf('- eins'#10'- zwei', cWide));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDocTaskLinesTests);

end.
