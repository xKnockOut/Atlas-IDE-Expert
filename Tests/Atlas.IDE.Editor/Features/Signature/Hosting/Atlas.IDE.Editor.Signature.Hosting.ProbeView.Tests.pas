unit Atlas.IDE.Editor.Signature.Hosting.ProbeView.Tests;

// Parameter-Hint für den Selbsttest (Atlas.IDE.Editor.Signature.Hosting.ProbeView, #3638): reicht an die eigentliche
// Ansicht weiter und meldet Signatur und aktiven Parameter; Verbergen nimmt beides zurück; ohne Meldeweg bleibt es
// bei der Weitergabe.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Signature.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureProbeViewTests = class
  private
    FInner: IAtlasSignatureView;
    FShown: Integer;
    FHidden: Integer;
    FSignature: TAtlasSelfTestValue;
    FParameter: TAtlasSelfTestValue;
    FView: IAtlasSignatureView;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Anzeigen geht an die eigentliche Ansicht und meldet Signatur und aktiven Parameter.</summary>
    [Test]
    procedure ShowForwardsAndPublishesLabelAndParameter;
    /// <summary>Ein Parameter außerhalb der Signatur gibt einen bereiten, leeren Parameter.</summary>
    [Test]
    procedure ParameterBeyondSignatureIsEmpty;
    /// <summary>Eine Signatur außerhalb der Hilfe gibt bereite, leere Texte.</summary>
    [Test]
    procedure SignatureBeyondHelpIsEmpty;
    /// <summary>Verbergen geht weiter und nimmt beide Prüfpunkte zurück.</summary>
    [Test]
    procedure HideForwardsAndWithdraws;
    /// <summary>Ohne Meldeweg wird nur weitergereicht.</summary>
    [Test]
    procedure WithoutPublishersOnlyForwards;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Signature.Hosting.ProbeView;

type
  TCountingView = class(TInterfacedObject, IAtlasSignatureView)
  private
    FOwner: TAtlasSignatureProbeViewTests;
  public
    constructor Create(AOwner: TAtlasSignatureProbeViewTests);
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    procedure HideSignature;
  end;

constructor TCountingView.Create(AOwner: TAtlasSignatureProbeViewTests);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TCountingView.ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
begin
  Inc(FOwner.FShown);
end;

procedure TCountingView.HideSignature;
begin
  Inc(FOwner.FHidden);
end;

function Help: TAtlasSignatureHelp;
var
  mParameter: TAtlasSignatureParameter;
begin
  Result := Default(TAtlasSignatureHelp);
  SetLength(Result.Signatures, 1);
  Result.Signatures[0].Label_ := 'procedure Add(A: Integer; B: string)';
  mParameter := Default(TAtlasSignatureParameter);
  mParameter.Start := 14;
  mParameter.Stop := 24;
  Result.Signatures[0].Parameters := TArray<TAtlasSignatureParameter>.Create(mParameter);
end;

{ TAtlasSignatureProbeViewTests }

procedure TAtlasSignatureProbeViewTests.Setup;
var
  mProbes: TAtlasSignatureProbes;
begin
  FShown := 0;
  FHidden := 0;
  FSignature := Default(TAtlasSelfTestValue);
  FParameter := Default(TAtlasSelfTestValue);
  FInner := TCountingView.Create(Self);
  mProbes.Text :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      FSignature := AValue;
    end;
  mProbes.Parameter :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      FParameter := AValue;
    end;
  FView := TAtlasSignatureProbeView.Create(FInner, mProbes);
end;

procedure TAtlasSignatureProbeViewTests.TearDown;
begin
  FView := nil;
  FInner := nil;
  FSignature := Default(TAtlasSelfTestValue);
  FParameter := Default(TAtlasSelfTestValue);
end;

procedure TAtlasSignatureProbeViewTests.ShowForwardsAndPublishesLabelAndParameter;
begin
  FView.ShowSignature(Help, 0, 0);
  Assert.AreEqual(1, FShown);
  Assert.IsTrue(FSignature.Ready);
  Assert.AreEqual('procedure Add(A: Integer; B: string)', FSignature.Text);
  Assert.IsTrue(FParameter.Ready);
  Assert.AreEqual('A: Integer', FParameter.Text);
end;

procedure TAtlasSignatureProbeViewTests.ParameterBeyondSignatureIsEmpty;
begin
  FView.ShowSignature(Help, 0, 5);
  Assert.IsTrue(FSignature.Ready);
  Assert.IsTrue(FParameter.Ready);
  Assert.AreEqual('', FParameter.Text);
end;

procedure TAtlasSignatureProbeViewTests.SignatureBeyondHelpIsEmpty;
begin
  FView.ShowSignature(Help, 3, 0);
  Assert.IsTrue(FSignature.Ready);
  Assert.AreEqual('', FSignature.Text);
  Assert.AreEqual('', FParameter.Text);
end;

procedure TAtlasSignatureProbeViewTests.HideForwardsAndWithdraws;
begin
  FView.ShowSignature(Help, 0, 0);
  FView.HideSignature;
  Assert.AreEqual(1, FHidden);
  Assert.IsFalse(FSignature.Ready);
  Assert.IsFalse(FParameter.Ready);
end;

procedure TAtlasSignatureProbeViewTests.WithoutPublishersOnlyForwards;
var
  mView: IAtlasSignatureView;
begin
  mView := TAtlasSignatureProbeView.Create(FInner, Default(TAtlasSignatureProbes));
  mView.ShowSignature(Help, 0, 0);
  mView.HideSignature;
  Assert.AreEqual(1, FShown);
  Assert.AreEqual(1, FHidden);
  Assert.IsFalse(FSignature.Ready);
end;

end.
