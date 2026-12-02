### Geändert

- Plugin: Der mitlaufende Kopf, die Paarfarben und die Blocklinien heißen im Modul Atlas.IDE.Editor nach Feature und Rolle (`Atlas.IDE.Editor.Structure.<Rolle>.<Sache>`). Das Hosting erreicht die Entscheidungen des Kopfs nur über `IAtlasStickyPlan` im Contract; Hover, CodeInsight-Manager und die Feature-Tabelle des Moduls kommen über die Composition des Features an den Kopf und die Paare (#3093).
