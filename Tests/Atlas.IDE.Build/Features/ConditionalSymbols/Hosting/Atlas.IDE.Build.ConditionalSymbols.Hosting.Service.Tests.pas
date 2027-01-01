unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Service.Tests;

// Dienst „Bedingte Symbole“ ohne Fenster: Eine Antwort nach dem Abmelden bleibt wirkungslos und wirft nicht
// (#4569), eine
// unlesbare Antwort und ein nicht startender Befehl werden gemeldet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasConditionalSymbolsServiceTests = class
  public
    [Test]
    procedure AnswerAfterCloseIsDropped;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure MissingServerIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.DialogCalls,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Providers.View,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Service;

/// <summary>Erzeugt in ACalls den Dienst mit Diensten, die in ACalls schreiben.</summary>
procedure Install(ACalls: TAtlasDialogCalls);
var
  mServices: TAtlasConditionalServices;
begin
  mServices := Default(TAtlasConditionalServices);
  mServices.Logic := TAtlasConditionalReader.Create;
  mServices.Run :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      ACalls.Done := ADone;
      Result := ACalls.Starts;
    end;
  mServices.Project :=
    function: string
    begin
      Result := 'C:\P\App.dproj';
    end;
  mServices.Message :=
    procedure(AText: string)
    begin
      ACalls.Message := AText;
    end;
  ACalls.Service := TAtlasConditionalSymbolsService.Create(mServices);
end;

{ TAtlasConditionalSymbolsServiceTests }

procedure TAtlasConditionalSymbolsServiceTests.AnswerAfterCloseIsDropped;
begin
  TAtlasDialogCalls.CheckSilentAfterClose(Install);
end;

procedure TAtlasConditionalSymbolsServiceTests.UnreadableAnswerIsReported;
var
  mCalls: TAtlasDialogCalls;
begin
  mCalls := TAtlasDialogCalls.Asked(Install, True);
  try
    mCalls.Done('');
    Assert.AreEqual(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoAnswer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsServiceTests.MissingServerIsReported;
var
  mCalls: TAtlasDialogCalls;
begin
  mCalls := TAtlasDialogCalls.Asked(Install, False);
  try
    Assert.AreEqual(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoServer), mCalls.Message);
  finally
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionalSymbolsServiceTests);

end.
