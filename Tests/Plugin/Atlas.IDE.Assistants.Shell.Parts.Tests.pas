/// <summary>Tests der Teile des Moduls KI-Assistenten (Parts), soweit sie ohne IDE laufen: das KI-Protokoll.</summary>
unit Atlas.IDE.Assistants.Shell.Parts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Start und Stopp des Teils „AssistantLog“ in der Reihenfolge, in der Base es beim Laden ruft.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsPartsTests = class
  private
    /// <summary>Teil „AssistantLog“.</summary>
    FPart: IAtlasFeaturePart;
    /// <summary>Teil AName aus der Feature-Tabelle des Moduls; nil, wenn es keines gibt.</summary>
    class function PartNamed(const AName: string): IAtlasFeaturePart; static;
  public
    /// <summary>Teile mit eigenem Zugang, ohne PrepareLog.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stoppt das Teil und gibt das Fenster frei, wie das Abmelden des Moduls.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Läuft Base schon, startet das Teil beim Bereitstellen, bevor die Composition PrepareLog ruft. Das
    /// ergab in 2.6.0-rc.2 eine Zugriffsverletzung, und die IDE lud das Package nicht.</summary>
    [Test]
    procedure LogStartsBeforePrepareLog;
    /// <summary>PrepareLog nach dem Start behält das Fenster des laufenden Teils.</summary>
    [Test]
    procedure PrepareLogAfterStartKeepsThePart;
    /// <summary>Nach dem Stoppen startet das Teil wieder (Schalter assistants.log).</summary>
    [Test]
    procedure LogStartsAgainAfterStop;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Providers.Parts,
  Atlas.IDE.Assistants.Shell.Parts;

{ TAtlasAssistantsPartsTests }

class function TAtlasAssistantsPartsTests.PartNamed(const AName: string): IAtlasFeaturePart;
var
  mPart: IAtlasFeaturePart;
begin
  Result := nil;
  for mPart in Parts(nil) do
  begin
    if mPart.Name = AName then
    begin
      Result := mPart;
    end;
  end;
end;

procedure TAtlasAssistantsPartsTests.Setup;
begin
  AttachParts(TAtlasAccessParts.Create(nil));
  FPart := PartNamed('AssistantLog');
  Assert.IsNotNull(FPart, 'Teil fehlt');
end;

procedure TAtlasAssistantsPartsTests.TearDown;
begin
  if (FPart <> nil) and FPart.IsActive then
  begin
    FPart.Stop;
  end;
  FPart := nil;
  ReleaseLog;
  AttachParts(nil);
end;

procedure TAtlasAssistantsPartsTests.LogStartsBeforePrepareLog;
begin
  FPart.Start;
  Assert.IsTrue(FPart.IsActive);
end;

procedure TAtlasAssistantsPartsTests.PrepareLogAfterStartKeepsThePart;
begin
  FPart.Start;
  PrepareLog;
  FPart.Stop;
  Assert.IsFalse(FPart.IsActive);
end;

procedure TAtlasAssistantsPartsTests.LogStartsAgainAfterStop;
begin
  FPart.Start;
  FPart.Stop;
  FPart.Start;
  Assert.IsTrue(FPart.IsActive);
end;

end.
