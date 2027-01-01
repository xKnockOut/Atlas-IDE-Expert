/// <summary>Bezeichner mitziehen (#658) ohne IDE: Lebensdauer, Anfrage und Befehle ohne laufendes Feature.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht. Den Ablauf einer Sitzung prüft
/// Atlas.IDE.Editor.LinkedEditing.Internals.Session.Tests.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Hosting.Editor.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor;

type
  /// <summary>Anfrage ohne Server: schreibt die Aufrufe mit.</summary>
  TLinkedQueryFake = class(TInterfacedObject, IAtlasLinkedEditingQuery)
  public
    /// <summary>Aufrufe in Reihenfolge, durch Komma getrennt.</summary>
    Calls: string;
    /// <inheritdoc/>
    procedure Watch(const ASurface: IAtlasEditSurface);
    /// <inheritdoc/>
    function Candidate: TAtlasLinkedCandidate;
    /// <inheritdoc/>
    procedure Prune;
    /// <inheritdoc/>
    procedure Drop;
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    procedure Shutdown;
  end;

  /// <summary>Anlegen, Beenden und Freigeben des Mitziehens.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasLinkedEditingEditorTests = class
  private
    FQuery: TLinkedQueryFake;
    FQueryRef: IAtlasLinkedEditingQuery;
    FEditing: TAtlasIdeLinkedEditing;
  public
    /// <summary>Legt das Mitziehen mit einer Anfrage ohne Server an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Wechsel der Ansicht verwirft die letzte Antwort; die Freigabe beendet die Anfrage.</summary>
    [Test]
    procedure DismissDropsAndFreeShutsDown;
    /// <summary>Ohne Install läuft nichts, und die Befehle tun nichts.</summary>
    [Test]
    procedure CompositionWithoutInstall;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Editor.LinkedEditing.Composition,
  Atlas.IDE.Editor.LinkedEditing.Providers.Rules;

{ TLinkedQueryFake }

procedure TLinkedQueryFake.Watch(const ASurface: IAtlasEditSurface);
begin
  // Der Takt läuft im Test nicht.
end;

function TLinkedQueryFake.Candidate: TAtlasLinkedCandidate;
begin
  Result := Default(TAtlasLinkedCandidate);
end;

procedure TLinkedQueryFake.Prune;
begin
  // Der Takt läuft im Test nicht.
end;

procedure TLinkedQueryFake.Drop;
begin
  Calls := Calls + 'Drop,';
end;

procedure TLinkedQueryFake.Forget;
begin
  Calls := Calls + 'Forget,';
end;

procedure TLinkedQueryFake.Shutdown;
begin
  Calls := Calls + 'Shutdown,';
end;

{ TAtlasLinkedEditingEditorTests }

procedure TAtlasLinkedEditingEditorTests.Setup;
begin
  FQuery := TLinkedQueryFake.Create;
  FQueryRef := FQuery;
  FEditing := TAtlasIdeLinkedEditing.Create(nil, nil, TAtlasLinkedEditingRules.New, FQueryRef,
    function(const AView: IOTAEditView): IAtlasEditSurface
    begin
      Result := nil;
    end);
end;

procedure TAtlasLinkedEditingEditorTests.TearDown;
begin
  FreeAndNil(FEditing);
  FQueryRef := nil;
  FQuery := nil;
end;

procedure TAtlasLinkedEditingEditorTests.DismissDropsAndFreeShutsDown;
begin
  Assert.IsFalse(FEditing.Active);
  FEditing.Dismiss;
  Assert.AreEqual('Drop,', FQuery.Calls);
  // Keine Editoransicht: nichts.
  FEditing.ViewModified(nil);
  FreeAndNil(FEditing);
  Assert.AreEqual('Drop,Shutdown,', FQuery.Calls);
end;

procedure TAtlasLinkedEditingEditorTests.CompositionWithoutInstall;
var
  mActions: TAtlasLinkedEditingActions;
begin
  mActions := TAtlasLinkedEditingComposition.Actions;
  mActions.Dismiss();
  mActions.Modified(nil);
  TAtlasLinkedEditingComposition.Uninstall;
  Assert.IsFalse(TAtlasLinkedEditingComposition.Active);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLinkedEditingEditorTests);

end.
