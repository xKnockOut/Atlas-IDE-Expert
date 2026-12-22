/// <summary>Symbolsuche des Servers für „Nach … umziehen“ verwaister Notizen.</summary>
/// <remarks>
/// Verwaiste Notizen (#3334): fragt den laufenden Server über TAtlasIdeHost nach der Klasse der verschwundenen Methode
/// (workspace/symbol) und reicht die Dateien aus der Antwort weiter. Die Antwort erreicht das Modul nur, solange es
/// angemeldet ist (Regel 3); ohne laufenden Server wird keiner gestartet. Die Composition reicht die Suche als
/// TAtlasMarksBase.FindMethod an die Notizen.</remarks>
unit Atlas.IDE.Bookmarks.Shell.NoteMoves;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Dateien, die die Klasse der Methode AMethod bzw. die freie Routine AMethod deklarieren; ADone im
/// Hauptthread, solange AScope offen ist. False ohne laufenden Server oder ohne Methode (dann ohne ADone).</summary>
function FindMovedMethod(const AScope: IAtlasModuleScope; const AMethod: string;
  const ADone: TProc<TArray<string>>): Boolean;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Bookmarks.Marks.NoteMoves;

const
  /// <summary>Die Suche läuft im Hintergrund; der Index großer Projekte antwortet auch unter Last in dieser Zeit.
  /// </summary>
  cTimeoutMs = 30000;

/// <summary>Rückruf zur Methode AMethod; eigene Routine, damit er nur seine Werte festhält.</summary>
function AnswerFor(const AMethod: string; const ADone: TProc<TArray<string>>): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      ADone(TAtlasNoteMoves.FilesOf(AAnswer, AMethod));
    end;
end;

function FindMovedMethod(const AScope: IAtlasModuleScope; const AMethod: string;
  const ADone: TProc<TArray<string>>): Boolean;
var
  mParams: string;
begin
  mParams := TAtlasNoteMoves.RequestOf(AMethod);
  Result := (AScope <> nil) and (mParams <> '') and TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Notes,
    TAtlasServerRequest.Create(TAtlasNoteMoves.cRequest, mParams, cTimeoutMs, nil), AnswerFor(AMethod, ADone));
end;

end.
