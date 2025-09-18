import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  title: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index:true },
  bodyMd: { uz:String, ru:String, en:String },
  cover: String,
  published: { type: Boolean, default: true }
},{timestamps:true});
export default mongoose.model('Post', schema);
