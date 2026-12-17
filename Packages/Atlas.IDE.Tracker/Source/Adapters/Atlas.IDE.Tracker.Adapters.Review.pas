/// <summary>Adapter: meldet das Ende der Tests aus Base an „Prüfen“ (IAtlasReviewTests).</summary>
/// <remarks>
/// „Prüfen“ (#2126), Rolle Adapters: TAtlasReviewTestsListener erfüllt
/// IAtlasTestsListener aus Atlas.IDE.Base.Foundation.Tests und meldet das Ende der
/// betroffenen Tests an IAtlasReviewTests (Atlas.IDE.Tracker.Issues.Contract.Review).
/// Anlegen und Anmelden nur in der Komposition des Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.Review;

interface

uses
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Contract.Review;

type
  /// <summary>Ende der Testläufe an AReview.</summary>
  TAtlasReviewTestsListener = class(TInterfacedObject, IAtlasTestsListener)
  private
    FReview: IAtlasReviewTests;
  public
    /// <summary>Hörer, der an AReview meldet.</summary>
    constructor Create(const AReview: IAtlasReviewTests);
    /// <inheritdoc/>
    procedure TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
  end;

implementation

{ TAtlasReviewTestsListener }

constructor TAtlasReviewTestsListener.Create(const AReview: IAtlasReviewTests);
begin
  inherited Create;
  FReview := AReview;
end;

procedure TAtlasReviewTestsListener.TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
begin
  // Welches Testprojekt lief, spielt für „Prüfen“ keine Rolle: Es wartet nur auf den einen Lauf.
  FReview.TestsFinished(APassed, AFailed);
end;

end.
