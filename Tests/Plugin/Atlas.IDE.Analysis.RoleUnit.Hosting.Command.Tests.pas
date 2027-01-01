/// <summary>Tests des Assistenten „Unit nach Architekturrolle“ (TAtlasIdeRoleUnit) ohne IDE.</summary>
unit Atlas.IDE.Analysis.RoleUnit.Hosting.Command.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Der Assistent braucht ein Projekt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasIdeRoleUnitTests = class
  private
    /// <summary>Gezeigte Meldungen.</summary>
    FMessages: Integer;
    /// <summary>Zählt eine Meldung.</summary>
    procedure Message(AText: string);
  public
    /// <summary>Ohne Projekt kommt eine Meldung statt des Dialogs; angelegt wird nichts.</summary>
    [Test]
    procedure WithoutProjectOnlyTellsSo;
  end;

implementation

uses
  Atlas.IDE.Analysis.RoleUnit.Contract,
  Atlas.IDE.Analysis.RoleUnit.Providers.Rules,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Command;

procedure TAtlasIdeRoleUnitTests.Message(AText: string);
begin
  Inc(FMessages);
end;

procedure TAtlasIdeRoleUnitTests.WithoutProjectOnlyTellsSo;
var
  mRules: IAtlasRoleUnitRules;
  mServices: TAtlasRoleUnitServices;
  mCommand: TAtlasIdeRoleUnit;
begin
  FMessages := 0;
  mRules := TAtlasRoleUnitRules.Create;
  mServices := Default(TAtlasRoleUnitServices);
  mServices.Message := Message;
  mCommand := TAtlasIdeRoleUnit.Create(mRules, mServices);
  try
    mCommand.Execute;
  finally
    mCommand.Free;
  end;
  Assert.AreEqual(1, FMessages, 'Meldungen');
end;

end.
