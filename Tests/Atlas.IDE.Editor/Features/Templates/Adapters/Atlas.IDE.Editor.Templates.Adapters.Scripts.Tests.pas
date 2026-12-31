unit Atlas.IDE.Editor.Templates.Adapters.Scripts.Tests;

// Tests für die Skripte der Engine „atlas“ (#2656) ohne IDE: Issue und Datum ohne Server, Ort nur auf Bedarf, aus
// ohne Ergebnis.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract;

type
  /// <summary>Nachgestellter Ort der Schreibmarke in der Methode Speichern.</summary>
  TFakeTemplatePlace = class(TInterfacedObject, IAtlasTemplatePlace)
  public
    Reads: Integer;
    procedure Read(var AValues: TAtlasTemplateValues);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTemplateScriptsAdapterTests = class
  private
    FPlace: TFakeTemplatePlace;
    FPlaceRef: IAtlasTemplatePlace;
    FEnabled: Boolean;
    /// <summary>Wert des ersten Platzhalters von AScript; '(leer)' ohne Ergebnis.</summary>
    function ValueOf(const AScript: string; const AIssue: TAtlasTemplateIssueFunc): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IssueWithoutAskingServer;
    [Test]
    procedure WithoutTrackerIssueIsEmpty;
    [Test]
    procedure AsksPlaceOnlyWhenNeeded;
    [Test]
    procedure DisabledGivesNothing;
  end;

implementation

uses
  Atlas.IDE.Editor.Templates.Providers.Rules,
  Atlas.IDE.Editor.Templates.Adapters.Scripts;

{ TFakeTemplatePlace }

procedure TFakeTemplatePlace.Read(var AValues: TAtlasTemplateValues);
begin
  Inc(Reads);
  AValues.MethodName := 'Speichern';
end;

{ TAtlasTemplateScriptsAdapterTests }

procedure TAtlasTemplateScriptsAdapterTests.Setup;
begin
  FPlace := TFakeTemplatePlace.Create;
  FPlaceRef := FPlace;
  FEnabled := True;
end;

procedure TAtlasTemplateScriptsAdapterTests.TearDown;
begin
  FPlaceRef := nil;
end;

function TAtlasTemplateScriptsAdapterTests.ValueOf(const AScript: string;
  const AIssue: TAtlasTemplateIssueFunc): string;
var
  mScripts: IAtlasCodeTemplateScripts;
  mPoints: TArray<TAtlasCodeTemplatePoint>;
begin
  mScripts := TAtlasTemplateScriptsAdapter.Create(TAtlasTemplateRules.New, FPlaceRef, AIssue,
    function: Boolean
    begin
      Result := FEnabled;
    end);
  mPoints := mScripts.Run(AScript, nil);
  if Length(mPoints) = 0 then
  begin
    Exit('(leer)');
  end;
  Result := mPoints[0].Value;
end;

procedure TAtlasTemplateScriptsAdapterTests.IssueWithoutAskingServer;
var
  mIssue: TAtlasTemplateIssueFunc;
begin
  mIssue :=
    function(out AKey, ATitle: string): Boolean
    begin
      AKey := '#2434';
      ATitle := 'Vorlagen';
      Result := True;
    end;
  Assert.AreEqual('2434', ValueOf('i := atlas.issue', mIssue));
  Assert.AreEqual('Vorlagen', ValueOf('i := atlas.issueTitle', mIssue));
  Assert.AreEqual(0, FPlace.Reads);
end;

procedure TAtlasTemplateScriptsAdapterTests.WithoutTrackerIssueIsEmpty;
begin
  Assert.AreEqual('', ValueOf('i := atlas.issue', nil));
end;

procedure TAtlasTemplateScriptsAdapterTests.AsksPlaceOnlyWhenNeeded;
begin
  Assert.AreEqual(10, Integer(Length(ValueOf('d := atlas.date', nil))));
  Assert.AreEqual(0, FPlace.Reads);
  Assert.AreEqual('Speichern', ValueOf('m := atlas.methodName', nil));
  Assert.AreEqual(1, FPlace.Reads);
end;

procedure TAtlasTemplateScriptsAdapterTests.DisabledGivesNothing;
begin
  FEnabled := False;
  Assert.AreEqual('(leer)', ValueOf('d := atlas.date', nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTemplateScriptsAdapterTests);

end.
