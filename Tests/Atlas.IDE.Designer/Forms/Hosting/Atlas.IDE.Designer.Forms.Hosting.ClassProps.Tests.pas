unit Atlas.IDE.Designer.Forms.Hosting.ClassProps.Tests;

// Tests für die Eigenschaften je Klasse (Atlas-Struktur #609, Datenbindung
// #610): Klassenkette bis TPersistent, Verweise auf Komponenten, genannte
// Eigenschaften und dass jede Klasse nur einmal ausgewertet wird.

interface

uses
  System.Classes,
  DUnitX.TestFramework;

type
  {$M+}
  TClassPropsTarget = class(TComponent)
  private
    FBuddy: TComponent;
    FData: TStrings;
    FCaption: string;
  published
    property Buddy: TComponent read FBuddy;
    property Data: TStrings read FData write FData;
    property Caption: string read FCaption write FCaption;
  end;

  TClassPropsChild = class(TClassPropsTarget)
  private
    FPartner: TClassPropsTarget;
  published
    property Partner: TClassPropsTarget read FPartner;
  end;
  {$M-}

  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerClassPropsTests = class
  public
    [Test]
    procedure ChainStopsBeforePersistent;
    [Test]
    procedure ComponentRefsOnlyComponents;
    [Test]
    procedure ReferencedSkipsSubComponents;
    [Test]
    procedure NamedInOrderOfNames;
    [Test]
    procedure EachClassOnce;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.IDE.Designer.Forms.Hosting.ClassProps;

function NamesOf(const AProps: TArray<PPropInfo>): string;
var
  mProp: PPropInfo;
begin
  Result := '';
  for mProp in AProps do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + string(mProp^.Name);
  end;
end;

procedure TAtlasDesignerClassPropsTests.ChainStopsBeforePersistent;
begin
  Assert.AreEqual('TClassPropsChild,TClassPropsTarget,TComponent',
    string.Join(',', TAtlasDesignerClassProps.ChainOf(TClassPropsChild)));
  Assert.AreEqual(0, Integer(Length(TAtlasDesignerClassProps.ChainOf(TPersistent))));
end;

procedure TAtlasDesignerClassPropsTests.ComponentRefsOnlyComponents;
var
  mProps: TAtlasDesignerClassProps;
begin
  mProps := TAtlasDesignerClassProps.Create(nil);
  try
    // Data ist ein Objekt, aber keine Komponente; Caption ein Text.
    Assert.AreEqual('Buddy', NamesOf(mProps.ComponentRefs(TClassPropsTarget)));
    Assert.IsTrue(NamesOf(mProps.ComponentRefs(TClassPropsChild)).Contains('Partner'));
    Assert.AreEqual(2, Integer(Length(mProps.ComponentRefs(TClassPropsChild))));
    Assert.AreEqual(0, Integer(Length(mProps.ComponentRefs(TComponent))));
  finally
    mProps.Free;
  end;
end;

procedure TAtlasDesignerClassPropsTests.ReferencedSkipsSubComponents;
var
  mProps: TAtlasDesignerClassProps;
  mChild: TClassPropsChild;
  mSub: TComponent;
  mRefs: TArray<TAtlasComponentRef>;
begin
  mProps := TAtlasDesignerClassProps.Create(nil);
  mChild := TClassPropsChild.Create(nil);
  try
    // Unterkomponente (wie EditLabel) fällt weg, ein leerer Verweis bleibt mit nil.
    mSub := TComponent.Create(mChild);
    mSub.SetSubComponent(True);
    mChild.FBuddy := mSub;
    mRefs := mProps.Referenced(mChild);
    Assert.AreEqual(1, Integer(Length(mRefs)));
    Assert.AreEqual('Partner', mRefs[0].Name);
    Assert.IsTrue(mRefs[0].Target = nil);
    mChild.FPartner := TClassPropsTarget.Create(mChild);
    mChild.FBuddy := nil;
    mRefs := mProps.Referenced(mChild);
    Assert.AreEqual(2, Integer(Length(mRefs)));
    // Reihenfolge der RTTI ist nicht festgelegt.
    Assert.IsTrue((mRefs[0].Target = mChild.FPartner) <> (mRefs[1].Target = mChild.FPartner));
    Assert.IsTrue((mRefs[0].Target = nil) <> (mRefs[1].Target = nil));
    mRefs := nil;
  finally
    mChild.Free;
    mProps.Free;
  end;
end;

procedure TAtlasDesignerClassPropsTests.NamedInOrderOfNames;
var
  mProps: TAtlasDesignerClassProps;
  mNamed: TArray<PPropInfo>;
begin
  mProps := TAtlasDesignerClassProps.Create(TArray<string>.Create('Caption', 'Missing', 'Buddy'));
  try
    mNamed := mProps.Named(TClassPropsChild);
    Assert.AreEqual(3, Integer(Length(mNamed)));
    Assert.AreEqual('Caption', string(mNamed[0]^.Name));
    Assert.IsTrue(mNamed[1] = nil, 'die Klasse hat keine Eigenschaft Missing');
    Assert.AreEqual('Buddy', string(mNamed[2]^.Name));
    mNamed := nil;
  finally
    mProps.Free;
  end;
end;

procedure TAtlasDesignerClassPropsTests.EachClassOnce;
var
  mProps: TAtlasDesignerClassProps;
begin
  mProps := TAtlasDesignerClassProps.Create(TArray<string>.Create('Caption'));
  try
    // Dasselbe Array (kein neues Auswerten): Zeiger auf die Daten gleich.
    Assert.AreEqual<Pointer>(Pointer(mProps.Chain(TClassPropsTarget)), Pointer(mProps.Chain(TClassPropsTarget)));
    Assert.AreEqual<Pointer>(Pointer(mProps.ComponentRefs(TClassPropsTarget)),
      Pointer(mProps.ComponentRefs(TClassPropsTarget)));
    Assert.AreEqual<Pointer>(Pointer(mProps.Named(TClassPropsTarget)), Pointer(mProps.Named(TClassPropsTarget)));
    Assert.AreEqual('TClassPropsTarget,TComponent', string.Join(',', mProps.Chain(TClassPropsTarget)));
  finally
    mProps.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerClassPropsTests);

end.
