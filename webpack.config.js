const path    = require("path")
const webpack = require("webpack")
const MiniCssExtractPlugin = require("mini-css-extract-plugin")
const { VueLoaderPlugin } = require('vue-loader');

module.exports = {
  devtool: "source-map",
  entry: {
    application: "./app/javascript/application.js",
    parts_vue: "./app/javascript/parts_vue.js",
    part_show_vue: "./app/javascript/part_show_vue.js",
    part_edit: "./app/javascript/part_edit.js",
    categories_vue: "./app/javascript/categories_vue.js",
  },
  resolve: {
    modules: ["app/javascript", "node_modules"],
  },
  output: {
    filename: "[name].js",
    sourceMapFilename: "[file].map",
    chunkFormat: "module",
    path: path.resolve(__dirname, "app/assets/builds"),
  },
  module: {
    rules: [
      {
        test: /\.(?:sa|sc|c)ss$/i,
        use: [MiniCssExtractPlugin.loader, "css-loader", "sass-loader"],
      },
      {
        test: /\.vue$/,
        loader: 'vue-loader'
      }
    ],
  },
  resolve: {
    // Add additional file types
    extensions: ['.js', '.jsx', '.mjs', '.scss', '.css', '.json'],
  },
  plugins: [
    new MiniCssExtractPlugin(),
    new VueLoaderPlugin(),
    new webpack.optimize.LimitChunkCountPlugin({
      maxChunks: 1
    })
  ]
}
