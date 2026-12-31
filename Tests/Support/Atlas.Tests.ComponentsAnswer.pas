unit Atlas.Tests.ComponentsAnswer;

// Testhilfe: Antwort des Servers zum Fenster „Atlas Components“ als gelesene Liste.

interface

uses
  Atlas.IDE.Build.Components.Contract;

type
  /// <summary>Liest Musterantworten des Servers.</summary>
  TTestComponentsAnswer = record
  public
    /// <summary>Liest AAnswer; eine unlesbare Antwort lässt den Test scheitern.</summary>
    class function Parse(const AAnswer: string): TAtlasComponentsSet; static;
  end;

implementation

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Components.Providers.View;

{ TTestComponentsAnswer }

class function TTestComponentsAnswer.Parse(const AAnswer: string): TAtlasComponentsSet;
var
  mLogic: IAtlasComponentsLogic;
begin
  mLogic := TAtlasComponentsReader.Create;
  Assert.IsTrue(mLogic.ParseSetText(AAnswer, Result), 'Antwort lesbar');
end;

end.
