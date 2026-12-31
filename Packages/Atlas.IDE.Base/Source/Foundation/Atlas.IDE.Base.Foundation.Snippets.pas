/// <summary>Vertrag für das Einsetzen von Code-Vorlagen im Editor.</summary>
/// <remarks>
/// Vertrag für das Einsetzen von Code-Vorlagen im Editor (#51, Modulregel 6): Erzeugen-Menü (#719) und ///-Gerüst
/// (#88) im Modul Editor geben Vorlage bzw. Platzhalter weiter; Einsetzen und Platzhalter-Modus (Tab springt weiter)
/// gehören der Vervollständigung. Ohne Anbieter setzt das Erzeugen-Menü keine Vorlage ein und das Gerüst bleibt ohne
/// Platzhalter-Modus. Nur Interfaces, keine Open Tools API.</remarks>
unit Atlas.IDE.Base.Foundation.Snippets;

interface

uses
  Atlas.Plugin.Completion.Contract;

type
  /// <summary>Vorlagen im oberen Editor einsetzen; zeigt er nicht die Datei AFileName, geschieht nichts. Alle
  /// Aufrufe im Hauptthread der IDE.</summary>
  IAtlasSnippetEditing = interface
    ['{1FCC232D-0F1B-4F6A-B7F0-AC13F23C5114}']
    /// <summary>ASnippet an der Schreibmarke einsetzen; mit Platzhaltern startet der Platzhalter-Modus.</summary>
    procedure Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
    /// <summary>Platzhalter-Modus für schon eingesetzten Text AExpansion ab Zeichen AOffset des Dokuments;
    /// ABefore: Dokument vor dem Einsetzen (Rückgängig).</summary>
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
  end;

implementation

end.
