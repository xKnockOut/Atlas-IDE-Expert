unit Mcp.Internals.UnitSplit.Roles.Tests;

// Tests des Rollenvorschlags beim Aufteilen (#3851, Stufe B): Rolle je Gruppe, Namen nach
// Ausgabeartefakt.Feature.Rolle.Sache und Importregeln der Rollen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Architecture.UnitSplit,
  Mcp.Internals.UnitSplit.Roles;

type
  [TestFixture]
  TUnitSplitRolesTests = class
  private
    FParts: TArray<TDeclarationPart>;
    FProposal: TUnitSplitProposal;
    FSaved: TTextLanguage;
    procedure AddPart(const AName: string; AShape: TDeclarationShape; const AAncestors: TArray<string>;
      ALines: Integer);
    procedure AddGroup(const AUnitName: string; const AMembers: TArray<string>);
    procedure AddUse(AFrom, ATo: Integer);
    function Suggest: TArray<TUnitSplitRoleSuggestion>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure InterfacesAndEnumsAreContract;
    [Test]
    procedure ClassOfAContractInterfaceIsProvider;
    [Test]
    procedure FormClassIsHosting;
    [Test]
    procedure SharedGroupIsInternals;
    [Test]
    procedure OtherClassesAreRoot;
    [Test]
    procedure NameComesFromTheLargestType;
    [Test]
    procedure KeepingGroupKeepsItsName;
    [Test]
    procedure ContractThatNeedsInternalsBecomesRoot;
    [Test]
    procedure ForbiddenImportIsWarned;
    [Test]
    procedure NamesFollowTheScheme;
    [Test]
    procedure MarkdownListsRolesAndWarnings;
    [Test]
    procedure JsonCarriesRoleNameAndWarnings;
    /// <summary>Wird eine Contract-Gruppe zur Root-Gruppe, gilt das auch für die, die sie benutzt (#4623).</summary>
    [Test]
    procedure ContractDemotionReachesItsUsers;
    /// <summary>Die Warnung nennt auch die Rolle Root beim Namen (#4623).</summary>
    [Test]
    procedure WarningNamesRoot;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON;

{ TUnitSplitRolesTests }

procedure TUnitSplitRolesTests.Setup;
begin
  FSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FParts := nil;
  FProposal := Default(TUnitSplitProposal);
  FProposal.UnitName := 'Atlas.Demo.Feature.Big';
end;

procedure TUnitSplitRolesTests.TearDown;
begin
  FParts := nil;
  FProposal := Default(TUnitSplitProposal);
  TAtlasLocale.Use(FSaved);
end;

procedure TUnitSplitRolesTests.AddPart(const AName: string; AShape: TDeclarationShape;
  const AAncestors: TArray<string>; ALines: Integer);
var
  mPart: TDeclarationPart;
begin
  mPart := Default(TDeclarationPart);
  mPart.Name := AName;
  mPart.Owner := AName;
  mPart.Names := [AName];
  mPart.Kind := TDeclarationPartKind.TypeDecl;
  mPart.Shape := AShape;
  mPart.InInterface := True;
  mPart.Ancestors := AAncestors;
  mPart.StartLine := 0;
  mPart.EndLine := ALines - 1;
  FParts := FParts + [mPart];
end;

procedure TUnitSplitRolesTests.AddGroup(const AUnitName: string; const AMembers: TArray<string>);
var
  mGroup: TUnitSplitGroup;
begin
  mGroup := Default(TUnitSplitGroup);
  mGroup.UnitName := AUnitName;
  mGroup.Members := AMembers;
  FProposal.Groups := FProposal.Groups + [mGroup];
end;

procedure TUnitSplitRolesTests.AddUse(AFrom, ATo: Integer);
var
  mUse: TUnitSplitUse;
begin
  mUse := Default(TUnitSplitUse);
  mUse.Target := ATo;
  mUse.InInterface := True;
  FProposal.Groups[AFrom].Uses_ := FProposal.Groups[AFrom].Uses_ + [mUse];
end;

function TUnitSplitRolesTests.Suggest: TArray<TUnitSplitRoleSuggestion>;
begin
  Result := TUnitSplitRoles.Suggest(FParts, FProposal);
end;

procedure TUnitSplitRolesTests.InterfacesAndEnumsAreContract;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('IRun', TDeclarationShape.InterfaceType, nil, 5);
  AddPart('TState', TDeclarationShape.EnumType, nil, 2);
  AddGroup('Atlas.Demo.Feature.Big', ['IRun', 'TState']);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Contract), Ord(mAnswer[0].Role));
end;

procedure TUnitSplitRolesTests.ClassOfAContractInterfaceIsProvider;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('IRun', TDeclarationShape.InterfaceType, nil, 5);
  AddPart('TRunner', TDeclarationShape.ClassType, ['TInterfacedObject', 'IRun'], 40);
  AddGroup('Atlas.Demo.Feature.Big', ['IRun']);
  AddGroup('Atlas.Demo.Feature.Big.Runner', ['TRunner']);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Providers), Ord(mAnswer[1].Role));
end;

procedure TUnitSplitRolesTests.FormClassIsHosting;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('TMainForm', TDeclarationShape.ClassType, ['TForm'], 90);
  AddGroup('Atlas.Demo.Feature.Big', ['TMainForm']);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Hosting), Ord(mAnswer[0].Role));
end;

procedure TUnitSplitRolesTests.SharedGroupIsInternals;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[0].Shared := True;
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Internals), Ord(mAnswer[0].Role));
end;

procedure TUnitSplitRolesTests.OtherClassesAreRoot;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('TBuilder', TDeclarationShape.ClassType, nil, 300);
  AddGroup('Atlas.Demo.Feature.Big.Builder', ['TBuilder']);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Root), Ord(mAnswer[0].Role));
  Assert.AreEqual('Atlas.Demo.Feature.Big.Builder', mAnswer[0].UnitName);
end;

procedure TUnitSplitRolesTests.NameComesFromTheLargestType;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('cTexts', TDeclarationShape.Other, nil, 400);
  FParts[0].Kind := TDeclarationPartKind.Constant;
  AddPart('TBuilder', TDeclarationShape.ClassType, nil, 30);
  AddGroup('Atlas.Demo.Feature.Big.X', ['cTexts', 'TBuilder']);
  mAnswer := Suggest;
  Assert.AreEqual('Atlas.Demo.Feature.Big.Builder', mAnswer[0].UnitName);
end;

procedure TUnitSplitRolesTests.KeepingGroupKeepsItsName;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('IRun', TDeclarationShape.InterfaceType, nil, 5);
  AddGroup('Atlas.Demo.Feature.Big', ['IRun']);
  FProposal.Groups[0].Keeps := True;
  mAnswer := Suggest;
  Assert.AreEqual('Atlas.Demo.Feature.Big', mAnswer[0].UnitName);
end;

procedure TUnitSplitRolesTests.ContractThatNeedsInternalsBecomesRoot;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('IRun', TDeclarationShape.InterfaceType, nil, 5);
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big', ['IRun']);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[1].Shared := True;
  AddUse(0, 1);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Root), Ord(mAnswer[0].Role));
  Assert.AreEqual(0, Integer(Length(mAnswer[0].Warnings)), 'als Root erlaubt, also keine Warnung');
end;

procedure TUnitSplitRolesTests.ForbiddenImportIsWarned;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('TMainForm', TDeclarationShape.ClassType, ['TForm'], 90);
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big', ['TMainForm']);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[1].Shared := True;
  AddUse(0, 1);
  mAnswer := Suggest;
  Assert.AreEqual(1, Integer(Length(mAnswer[0].Warnings)));
  Assert.IsTrue(mAnswer[0].Warnings[0].Contains('Hosting'), mAnswer[0].Warnings[0]);
  Assert.IsTrue(mAnswer[0].Warnings[0].Contains('Internals'), mAnswer[0].Warnings[0]);
end;

procedure TUnitSplitRolesTests.NamesFollowTheScheme;
begin
  Assert.AreEqual('Atlas.Demo.Feature.Contract.Run',
    TUnitSplitRoles.NameFor('Atlas.Demo.Feature.Providers.Big', 'Run', TUnitSplitRole.Contract));
  Assert.AreEqual('Atlas.Demo.Feature.Big.Providers.Run',
    TUnitSplitRoles.NameFor('Atlas.Demo.Feature.Big', 'Run', TUnitSplitRole.Providers));
  Assert.AreEqual('Atlas.Demo.Feature.Big.Run',
    TUnitSplitRoles.NameFor('Atlas.Demo.Feature.Big', 'Run', TUnitSplitRole.Root));
  Assert.AreEqual('Big.Run', TUnitSplitRoles.NameFor('Big', 'Run', TUnitSplitRole.Root));
end;

procedure TUnitSplitRolesTests.MarkdownListsRolesAndWarnings;
var
  mText: string;
begin
  AddPart('TMainForm', TDeclarationShape.ClassType, ['TForm'], 90);
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big', ['TMainForm']);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[1].Shared := True;
  AddUse(0, 1);
  mText := TUnitSplitRoles.Markdown(FProposal, Suggest);
  Assert.IsTrue(mText.Contains('| Atlas.Demo.Feature.Big.Internals | Internals | Atlas.Demo.Feature.Big.Internals.Box |'), mText);
  Assert.IsTrue(mText.Contains('Hosting'), mText);
end;

procedure TUnitSplitRolesTests.JsonCarriesRoleNameAndWarnings;
var
  mItems: TJSONArray;
  mFirst: TJSONObject;
begin
  AddPart('TMainForm', TDeclarationShape.ClassType, ['TForm'], 90);
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big', ['TMainForm']);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[1].Shared := True;
  AddUse(0, 1);
  mItems := TUnitSplitRoles.JsonArray(FProposal, Suggest);
  try
    Assert.AreEqual(2, mItems.Count);
    mFirst := mItems.Items[0] as TJSONObject;
    Assert.AreEqual('Hosting', mFirst.GetValue<string>('role'));
    Assert.AreEqual('Atlas.Demo.Feature.Big.Hosting.MainForm', mFirst.GetValue<string>('proposal'));
    Assert.AreEqual(1, (mFirst.GetValue('warnings') as TJSONArray).Count);
  finally
    mItems.Free;
  end;
end;

procedure TUnitSplitRolesTests.ContractDemotionReachesItsUsers;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('IOuter', TDeclarationShape.InterfaceType, nil, 5);
  AddPart('IInner', TDeclarationShape.InterfaceType, nil, 5);
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big', ['IOuter']);
  AddGroup('Atlas.Demo.Feature.Big.Inner', ['IInner']);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  FProposal.Groups[2].Shared := True;
  AddUse(0, 1);
  AddUse(1, 2);
  mAnswer := Suggest;
  Assert.AreEqual(Ord(TUnitSplitRole.Root), Ord(mAnswer[1].Role));
  Assert.AreEqual(Ord(TUnitSplitRole.Root), Ord(mAnswer[0].Role));
  Assert.AreEqual(0, Integer(Length(mAnswer[0].Warnings)));
end;

procedure TUnitSplitRolesTests.WarningNamesRoot;
var
  mAnswer: TArray<TUnitSplitRoleSuggestion>;
begin
  AddPart('TBox', TDeclarationShape.ClassType, nil, 10);
  AddPart('TLauf', TDeclarationShape.ClassType, nil, 10);
  AddGroup('Atlas.Demo.Feature.Big.Internals', ['TBox']);
  AddGroup('Atlas.Demo.Feature.Big', ['TLauf']);
  FProposal.Groups[0].Shared := True;
  AddUse(0, 1);
  mAnswer := Suggest;
  Assert.AreEqual(1, Integer(Length(mAnswer[0].Warnings)));
  Assert.IsTrue(mAnswer[0].Warnings[0].Contains('(Root)'), mAnswer[0].Warnings[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitRolesTests);

end.
