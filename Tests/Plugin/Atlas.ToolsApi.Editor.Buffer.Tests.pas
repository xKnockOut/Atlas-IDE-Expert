unit Atlas.ToolsApi.Editor.Buffer.Tests;

// Lesen aus dem Editorpuffer (Atlas.ToolsApi.Editor.Buffer, #3536): Das Testprogramm läuft außerhalb der IDE
// (BorlandIDEServices = nil). Geprüft werden die Umrechnung von Positionen, die Antworten ohne IDE (keine Ansicht,
// kein Puffer, kein Formular) und die Erkennung des Editorfensters an der Klasse. Lesen aus dem Puffer, Tabulatorweite
// und Einrückung kommen aus Atlas.Plugin.Editor.BufferText (getestet in Atlas.Tests), den Puffer selbst gibt es nur
// in der IDE.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms;

type
  [TestFixture]
  TEditorBufferTests = class
  private
    FForm: TForm;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CharOffsetCountsLines;
    [Test]
    procedure ByteOffsetCountsUtf8Bytes;
    [Test]
    procedure WithoutIdeThereIsNoView;
    [Test]
    procedure WithoutViewNoFileIsShown;
    [Test]
    procedure WithoutIdeThereIsNoActiveUnit;
    [Test]
    procedure CursorIsNowhereWithoutIde;
    [Test]
    procedure TopFileNameIsEmptyWithoutIde;
    [Test]
    procedure NoFormEditorInFrontWithoutIde;
    [Test]
    procedure WithViewIgnoresAnObjectThatIsNoEditView;
    [Test]
    procedure WithViewIgnoresNil;
    [Test]
    procedure NoWindowIsNotTheEditor;
    [Test]
    procedure AFormIsNotTheEditor;
    [Test]
    procedure AControlOfClassTEditControlIsTheEditor;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer;

type
  /// <summary>Gleicher Klassenname wie das Editorfenster der IDE: IsEditorWindow erkennt es daran.</summary>
  TEditControl = class(TCustomControl);

{ TEditorBufferTests }

procedure TEditorBufferTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TEditorBufferTests.CharOffsetCountsLines;
begin
  Assert.AreEqual(0, TAtlasEditorBuffer.CharOffset('ab'#10'cd', 0, 0));
  Assert.AreEqual(4, TAtlasEditorBuffer.CharOffset('ab'#10'cd', 1, 1));
  Assert.AreEqual(5, TAtlasEditorBuffer.CharOffset('ab'#13#10'cd', 1, 1));
end;

procedure TEditorBufferTests.ByteOffsetCountsUtf8Bytes;
begin
  // „ä“ belegt zwei Bytes.
  Assert.AreEqual(2, TAtlasEditorBuffer.ByteOffset('äb'#10'c', 0, 1));
  Assert.AreEqual(4, TAtlasEditorBuffer.ByteOffset('äb'#10'c', 1, 0));
  Assert.AreEqual(0, TAtlasEditorBuffer.ByteOffset('', 0, 0));
end;

procedure TEditorBufferTests.WithoutIdeThereIsNoView;
begin
  Assert.IsNull(TAtlasEditorBuffer.ActiveView, 'ActiveView');
  Assert.IsNull(TAtlasEditorBuffer.TopView, 'TopView');
  Assert.IsNull(TAtlasEditorBuffer.CodeInsightView, 'CodeInsightView');
  Assert.IsNull(TAtlasEditorBuffer.TopSourceView, 'TopSourceView');
end;

procedure TEditorBufferTests.WithoutViewNoFileIsShown;
begin
  Assert.IsFalse(TAtlasEditorBuffer.Shows(nil, 'C:\P\A.pas'));
  Assert.IsFalse(TAtlasEditorBuffer.Shows(nil, ''), 'auch nicht die leere Datei');
end;

procedure TEditorBufferTests.WithoutIdeThereIsNoActiveUnit;
begin
  Assert.AreEqual('', TAtlasEditorBuffer.ActiveFileName);
  Assert.AreEqual('', TAtlasEditorBuffer.ActiveUnitName);
end;

procedure TEditorBufferTests.CursorIsNowhereWithoutIde;
begin
  Assert.IsFalse(TAtlasEditorBuffer.CursorAt('C:\p\Unit1.pas', 1, 1));
end;

procedure TEditorBufferTests.TopFileNameIsEmptyWithoutIde;
begin
  Assert.AreEqual('', TAtlasEditorBuffer.TopFileName);
end;

procedure TEditorBufferTests.NoFormEditorInFrontWithoutIde;
begin
  Assert.IsFalse(TAtlasEditorBuffer.FormEditorInFront);
end;

procedure TEditorBufferTests.WithViewIgnoresAnObjectThatIsNoEditView;
var
  mObject: IInterface;
  mCalled: Boolean;
begin
  mCalled := False;
  mObject := TInterfacedObject.Create;
  TAtlasEditorBuffer.WithView(mObject,
    procedure(const AView: IOTAEditView)
    begin
      mCalled := True;
    end);
  Assert.IsFalse(mCalled);
end;

procedure TEditorBufferTests.WithViewIgnoresNil;
var
  mCalled: Boolean;
begin
  mCalled := False;
  TAtlasEditorBuffer.WithView(nil,
    procedure(const AView: IOTAEditView)
    begin
      mCalled := True;
    end);
  Assert.IsFalse(mCalled);
end;

procedure TEditorBufferTests.NoWindowIsNotTheEditor;
begin
  Assert.IsFalse(TAtlasEditorBuffer.IsEditorWindow(0));
end;

procedure TEditorBufferTests.AFormIsNotTheEditor;
begin
  FForm := TForm.CreateNew(nil);
  FForm.HandleNeeded;
  Assert.IsFalse(TAtlasEditorBuffer.IsEditorWindow(FForm.Handle));
end;

procedure TEditorBufferTests.AControlOfClassTEditControlIsTheEditor;
var
  mEditor: TEditControl;
begin
  FForm := TForm.CreateNew(nil);
  mEditor := TEditControl.Create(FForm);
  mEditor.Parent := FForm;
  mEditor.HandleNeeded;
  Assert.IsTrue(TAtlasEditorBuffer.IsEditorWindow(mEditor.Handle));
  Assert.IsFalse(TAtlasEditorBuffer.IsEditorWindow(FForm.Handle), 'die Form ist es nicht');
end;

end.
