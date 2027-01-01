/// <summary>Vertrag des Features Schnellbefehle: Platzhalter-Modus von außen, Ereignis nach jeder Änderung im Editor.
/// </summary>
/// <remarks>
/// Schnellbefehle mit „/“ nach Enter (#293) und ///-Gerüste (#88). Woran Atlas einen Befehl erkennt, steht in
/// Atlas.IDE.Editor.Framework.Typing.SlashTrigger.</remarks>
unit Atlas.IDE.Editor.SlashCommands.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract;

type
  /// <summary>Platzhalter-Modus für eingesetzten Text in der Datei AFileName: ABefore = Puffertext vorher, AOffset =
  /// Anfang im Puffer.</summary>
  TAtlasSlashPlaceholdersProc = reference to procedure(const AFileName, ABefore: string; AOffset: Integer;
    const AExpansion: TAtlasSnippetExpansion);

  /// <summary>Ereignisse des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasSlashCommandActions = record
    /// <summary>Nach jeder Änderung im Editor, mit der Ansicht (IOTAEditView als IInterface): Schnellbefehle und
    /// ///-Gerüste auslösen.</summary>
    EditorModified: TProc<IInterface>;
  end;

implementation

end.
